import Foundation

/// Categoría de elementos de limpieza
public enum LumaJunkCategory: String, CaseIterable, Identifiable, Codable {
    case userCaches = "Cachés de Usuario"
    case systemLogs = "Registros del Sistema"
    case trash = "Papelera"
    case xcodeJunk = "Basura de Xcode"
    case mailDownloads = "Descargas de Correo"
    case browserCaches = "Cachés de Navegadores"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .userCaches: return "sparkles"
        case .systemLogs: return "doc.text.magnifyingglass"
        case .trash: return "trash"
        case .xcodeJunk: return "hammer"
        case .mailDownloads: return "envelope.open"
        case .browserCaches: return "globe"
        }
    }
    
    public var description: String {
        switch self {
        case .userCaches: return "Cachés temporales generadas por aplicaciones."
        case .systemLogs: return "Registros antiguos y reportes de diagnóstico."
        case .trash: return "Archivos descartados que permanecen en la papelera."
        case .xcodeJunk: return "DerivedData, archivos de compilación y cachés de simuladores."
        case .mailDownloads: return "Adjuntos locales de Mail, Spark y Outlook."
        case .browserCaches: return "Cachés de Safari, Chrome, Firefox, Brave y Edge."
        }
    }
}

/// Elemento individual de archivo escaneado con fecha y metadatos
public struct LumaJunkItem: Identifiable, Hashable {
    public let id: UUID
    public let snapshot: FileSnapshot?
    public let url: URL
    public let name: String
    public let size: Int64
    public let modificationDate: Date
    public let category: LumaJunkCategory
    public var isSelected: Bool
    
    public init(
        url: URL,
        size: Int64,
        category: LumaJunkCategory,
        modificationDate: Date = Date(),
        isSelected: Bool = true
    ) {
        self.id = UUID()
        self.snapshot = try? FileSnapshot.capture(url)
        self.url = url
        self.name = url.lastPathComponent
        self.size = size
        self.category = category
        self.modificationDate = modificationDate
        self.isSelected = isSelected
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
    
    public var formattedDate: String {
        let f = DateFormatter()
        f.dateStyle = .short
        f.timeStyle = .short
        return f.string(from: modificationDate)
    }
}

/// Grupo de elementos dentro de una categoría
public struct LumaJunkGroup: Identifiable {
    public let category: LumaJunkCategory
    public var items: [LumaJunkItem]
    public var isSelected: Bool
    
    public var id: String { category.rawValue }
    
    public init(category: LumaJunkCategory, items: [LumaJunkItem], isSelected: Bool = true) {
        self.category = category
        self.items = items
        self.isSelected = isSelected
    }
    
    public var totalSize: Int64 {
        items.reduce(0) { $0 + $1.size }
    }
    
    public var selectedSize: Int64 {
        items.filter { $0.isSelected }.reduce(0) { $0 + $1.size }
    }
    
    public var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }
    
    public var formattedSelectedSize: String {
        ByteCountFormatter.string(fromByteCount: selectedSize, countStyle: .file)
    }
}

/// Motor de escaneo y limpieza rápida con soporte de purga inmediata y cálculo unificado
public final class SmartScanEngine {
    private let fileManager = FileManager.default
    public let diagnostics = ScanDiagnostics()
    
    public init() {}
    
    /// Escanea las categorías de limpieza de forma asíncrona
    public func scan(
        progress: @escaping (String, Double) -> Void
    ) async -> [LumaJunkGroup] {
        diagnostics.reset()
        var groups: [LumaJunkGroup] = []
        let home = fileManager.homeDirectoryForCurrentUser
        let settings = SettingsManager.shared.settings
        
        let allCategories = LumaJunkCategory.allCases.filter { cat in
            settings.defaultSmartScanCategories.contains(cat.rawValue)
        }
        let total = Double(allCategories.count)
        
        for (idx, cat) in allCategories.enumerated() {
            if Task.isCancelled { break }
            let frac = total > 0 ? Double(idx) / total : 0.0
            progress("Escaneando \(cat.rawValue)...", frac)
            
            let items = await scanCategory(cat, home: home, whitelist: settings.whitelist)
            if !items.isEmpty {
                groups.append(LumaJunkGroup(category: cat, items: items))
            }
        }
        
        progress("Escaneo finalizado", 1.0)
        return deduplicate(groups)
    }

    public func deduplicate(_ groups: [LumaJunkGroup]) -> [LumaJunkGroup] {
        let retained = Set(FileOperations.nonOverlapping(groups.flatMap { $0.items }, url: { $0.url }).map { $0.id })
        return groups.compactMap { group in
            let items = group.items.filter { retained.contains($0.id) }
            return items.isEmpty ? nil : LumaJunkGroup(category: group.category, items: items, isSelected: group.isSelected)
        }
    }
    
    private func scanCategory(_ category: LumaJunkCategory, home: URL, whitelist: [String]) async -> [LumaJunkItem] {
        var targets: [URL] = []
        
        switch category {
        case .userCaches:
            targets.append(home.appendingPathComponent("Library/Caches", isDirectory: true))
        case .systemLogs:
            targets.append(home.appendingPathComponent("Library/Logs", isDirectory: true))
            targets.append(URL(fileURLWithPath: "/Library/Logs/DiagnosticReports", isDirectory: true))
        case .trash:
            // Unificado con SystemMetrics para total exactitud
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
            targets.append(home.appendingPathComponent("Library/Caches/Google/Chrome/Default/Cache", isDirectory: true))
            targets.append(home.appendingPathComponent("Library/Caches/BraveSoftware/Brave-Browser/Default/Cache", isDirectory: true))
            targets.append(home.appendingPathComponent("Library/Containers/com.apple.Safari/Data/Library/Caches", isDirectory: true))
            targets.append(home.appendingPathComponent("Library/Caches/Firefox/Profiles", isDirectory: true))
        }
        
        var scannedItems: [LumaJunkItem] = []
        let resourceKeys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey, .isDirectoryKey]
        
        for target in targets {
            if SecurityGuard.excludedFromScan(target, settings: SettingsManager.shared.settings) { continue }
            if category == .userCaches || category == .xcodeJunk || category == .trash {
                do {
                    let contents = try fileManager.contentsOfDirectory(at: target, includingPropertiesForKeys: resourceKeys, options: [])
                    for item in contents {
                        if SecurityGuard.excludedFromScan(item, settings: SettingsManager.shared.settings) { continue }
                        let (isSafe, _) = SecurityGuard.validate(url: item, whitelist: whitelist)
                        guard isSafe else { continue }
                        
                        let size = calculateSize(of: item)
                        // Para la papelera mostramos todo; para cachés grandes > 1MB
                        let threshold: Int64 = (category == .trash) ? 0 : (1024 * 1024)
                        if size > threshold {
                            let vals = try? item.resourceValues(forKeys: [.contentModificationDateKey])
                            let modDate = vals?.contentModificationDate ?? Date()
                            scannedItems.append(LumaJunkItem(url: item, size: size, category: category, modificationDate: modDate, isSelected: category != .trash && category != .mailDownloads && !item.path.contains("/Archives/")))
                        }
                    }
                } catch { diagnostics.record(target, error, optional: true) }
            } else {
                let (isSafe, _) = SecurityGuard.validate(url: target, whitelist: whitelist)
                if isSafe {
                    let size = FileInventory.size(target, diagnostics: diagnostics, optional: true)
                    if size > 0 {
                        let vals = try? target.resourceValues(forKeys: [.contentModificationDateKey])
                        let modDate = vals?.contentModificationDate ?? Date()
                        scannedItems.append(LumaJunkItem(url: target, size: size, category: category, modificationDate: modDate, isSelected: category != .mailDownloads))
                    }
                }
            }
        }
        
        return scannedItems.sorted { $0.size > $1.size }
    }
    
    public func calculateSize(of url: URL) -> Int64 {
        FileInventory.size(url, diagnostics: diagnostics)
    }

    public func clean(items: [LumaJunkItem], progress: @escaping (LumaJunkItem, Double) -> Void) async -> (cleanedBytes: Int64, realFreedBytes: Int64, errors: [String]) {
        let settings = SettingsManager.shared.settings
        let selected = FileOperations.nonOverlapping(items.filter { $0.isSelected }, url: { $0.url })
        var bytes: Int64 = 0
        var errors: [String] = []
        // Medir por volumen; la variación es una observación, no una atribución exacta.
        var volumes: [String: URL] = [:]
        for item in selected {
            if let volume = try? item.url.resourceValues(forKeys: [.volumeURLKey]).volume {
                volumes[volume.path] = volume
            }
        }
        let before = volumes.mapValues { SystemMetrics.shared.getVolumeFreeBytes(for: $0) }
        for (index, item) in selected.enumerated() {
            if Task.isCancelled { errors.append("Limpieza cancelada; quedan elementos sin procesar."); break }
            progress(item, Double(index) / Double(max(1, selected.count)))
            let result = FileOperations.run([FileOperationTarget(url: item.url, size: item.size, snapshot: item.snapshot)], module: "SmartScan", settings: settings, permanently: item.category == .trash)
            bytes += result.cleanedBytes; errors += result.errors
        }
        let observed = volumes.reduce(Int64(0)) { value, entry in
            value + max(0, SystemMetrics.shared.getVolumeFreeBytes(for: entry.value) - (before[entry.key] ?? 0))
        }
        return (bytes, settings.dryRunMode || settings.useTrash ? 0 : observed, errors)
    }
}
