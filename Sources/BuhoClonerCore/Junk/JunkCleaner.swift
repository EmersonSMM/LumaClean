import Foundation

/// Motor principal de escaneo y limpieza rápida (Flash Clean)
public final class JunkCleaner {
    private let fileManager = FileManager.default
    
    public init() {}
    
    /// Escanea todas las categorías de archivos residuales del sistema
    public func scan(progressHandler: @escaping (String, Double) -> Void) async -> [ScannedCategoryGroup] {
        var results: [ScannedCategoryGroup] = []
        let home = fileManager.homeDirectoryForCurrentUser
        
        let categories = CleanerCategory.allCases
        let totalCategories = Double(categories.count)
        
        for (index, category) in categories.enumerated() {
            let baseProgress = Double(index) / totalCategories
            progressHandler("Escaneando \(category.rawValue)...", baseProgress)
            
            let items = await scanCategory(category, home: home)
            if !items.isEmpty {
                results.append(ScannedCategoryGroup(category: category, items: items))
            }
        }
        
        progressHandler("Escaneo completado", 1.0)
        return results
    }
    
    private func scanCategory(_ category: CleanerCategory, home: URL) async -> [ScannedFileItem] {
        var targets: [URL] = []
        
        switch category {
        case .userCaches:
            targets.append(home.appendingPathComponent("Library/Caches", isDirectory: true))
            
        case .systemLogs:
            targets.append(home.appendingPathComponent("Library/Logs", isDirectory: true))
            targets.append(URL(fileURLWithPath: "/Library/Logs/DiagnosticReports", isDirectory: true))
            
        case .trash:
            targets.append(home.appendingPathComponent(".Trash", isDirectory: true))
            
        case .xcodeJunk:
            targets.append(home.appendingPathComponent("Library/Developer/Xcode/DerivedData", isDirectory: true))
            targets.append(home.appendingPathComponent("Library/Developer/Xcode/Archives", isDirectory: true))
            targets.append(home.appendingPathComponent("Library/Developer/Xcode/iOS DeviceSupport", isDirectory: true))
            
        case .mailDownloads:
            targets.append(home.appendingPathComponent("Library/Containers/com.apple.mail/Data/Library/Mail Downloads", isDirectory: true))
            targets.append(home.appendingPathComponent("Library/Containers/com.readdle.SparkDesktop.appstore/Data/Library/Caches/Spark Desktop/messagesData", isDirectory: true))
            targets.append(home.appendingPathComponent("Library/Containers/com.microsoft.Outlook/Data/tmp/Outlook Temp", isDirectory: true))
            
        case .browserCaches:
            // Google Chrome
            targets.append(home.appendingPathComponent("Library/Caches/Google/Chrome/Default/Cache", isDirectory: true))
            // Brave Browser
            targets.append(home.appendingPathComponent("Library/Caches/BraveSoftware/Brave-Browser/Default/Cache", isDirectory: true))
            // Safari Caches
            targets.append(home.appendingPathComponent("Library/Containers/com.apple.Safari/Data/Library/Caches", isDirectory: true))
            // Firefox Caches
            targets.append(home.appendingPathComponent("Library/Caches/Firefox/Profiles", isDirectory: true))
        }
        
        var scannedItems: [ScannedFileItem] = []
        
        for target in targets {
            guard fileManager.fileExists(atPath: target.path) else { continue }
            
            // Para carpetas principales como Caches o DerivedData, tomamos subdirectorios de primer nivel
            if category == .userCaches || category == .xcodeJunk || category == .trash {
                if let contents = try? fileManager.contentsOfDirectory(at: target, includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isDirectoryKey], options: [.skipsHiddenFiles]) {
                    for itemURL in contents {
                        let size = calculateSize(of: itemURL)
                        if size > 1024 * 1024 { // Al menos 1MB para evitar ruido
                            scannedItems.append(ScannedFileItem(url: itemURL, size: size, category: category))
                        }
                    }
                }
            } else {
                let size = calculateSize(of: target)
                if size > 0 {
                    scannedItems.append(ScannedFileItem(url: target, size: size, category: category))
                }
            }
        }
        
        return scannedItems.sorted { $0.size > $1.size }
    }
    
    /// Calcula el tamaño recursivo de un archivo o directorio
    public func calculateSize(of url: URL) -> Int64 {
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        
        if !isDir.boolValue {
            let attrs = try? fileManager.attributesOfItem(atPath: url.path)
            return (attrs?[.size] as? Int64) ?? 0
        }
        
        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey],
            options: [],
            errorHandler: nil
        ) else { return 0 }
        
        var totalSize: Int64 = 0
        for case let fileURL as URL in enumerator {
            let resourceValues = try? fileURL.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey])
            let size = resourceValues?.totalFileAllocatedSize ?? resourceValues?.fileAllocatedSize ?? resourceValues?.fileSize ?? 0
            totalSize += Int64(size)
        }
        
        return totalSize
    }
    
    /// Limpia los elementos seleccionados
    public func clean(items: [ScannedFileItem], progressHandler: @escaping (ScannedFileItem, Double) -> Void) async -> (cleanedBytes: Int64, errors: [String]) {
        var cleanedBytes: Int64 = 0
        var errors: [String] = []
        let selected = items.filter { $0.isSelected }
        let total = Double(selected.count)
        
        for (index, item) in selected.enumerated() {
            let progress = total > 0 ? Double(index) / total : 1.0
            progressHandler(item, progress)
            
            do {
                if fileManager.fileExists(atPath: item.url.path) {
                    try fileManager.removeItem(at: item.url)
                    cleanedBytes += item.size
                }
            } catch {
                errors.append("Error eliminando \(item.name): \(error.localizedDescription)")
            }
        }
        
        return (cleanedBytes, errors)
    }
}
