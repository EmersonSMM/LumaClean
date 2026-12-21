import Foundation

public enum LumaLargeFileCategory: String, CaseIterable, Identifiable, Codable {
    case all = "Todos"
    case video = "Vídeos y Multimedia"
    case archives = "Archivos Comprimidos"
    case documents = "Documentos y PDFs"
    case diskImages = "Imágenes de Disco (.dmg/.iso)"
    case other = "Otros Archivos"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .video: return "film"
        case .archives: return "archivebox"
        case .documents: return "doc.text"
        case .diskImages: return "opticaldisc"
        case .other: return "doc"
        }
    }
    
    public static func category(for fileExtension: String) -> LumaLargeFileCategory {
        let ext = fileExtension.lowercased()
        switch ext {
        case "mp4", "mov", "mkv", "avi", "m4v", "wmv", "flv", "mp3", "wav", "aac":
            return .video
        case "zip", "tar", "gz", "tgz", "bz2", "7z", "rar", "xz":
            return .archives
        case "pdf", "docx", "pptx", "xlsx", "pages", "key", "numbers", "txt":
            return .documents
        case "dmg", "iso", "img", "vmdk", "sparseimage", "sparsebundle":
            return .diskImages
        default:
            return .other
        }
    }
}

public struct LumaLargeFileItem: Identifiable, Hashable {
    public let id: UUID
    public let snapshot: FileSnapshot?
    public let url: URL
    public let name: String
    public let size: Int64
    public let category: LumaLargeFileCategory
    public let modificationDate: Date
    public var isSelected: Bool
    
    public init(url: URL, size: Int64, category: LumaLargeFileCategory, modificationDate: Date, isSelected: Bool = false) {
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
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: modificationDate)
    }
}

public final class LargeFilesEngine {
    private let fileManager = FileManager.default
    public let diagnostics = ScanDiagnostics()
    
    public init() {}
    
    public func scan(
        rootURL: URL? = nil,
        minSizeBytes: Int64 = 50 * 1024 * 1024,
        progress: @escaping (String, Double) -> Void
    ) async -> [LumaLargeFileItem] {
        diagnostics.reset()
        var results: [LumaLargeFileItem] = []
        let target = rootURL ?? SystemMetrics.defaultScanRoot
        let settings = SettingsManager.shared.settings
        let whitelist = settings.whitelist
        
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey, .isDirectoryKey, .isSymbolicLinkKey, .isVolumeKey]
        
        if SecurityGuard.excludedFromScan(target, settings: SettingsManager.shared.settings) { return [] }
        do { _ = try fileManager.contentsOfDirectory(at: target, includingPropertiesForKeys: nil) }
        catch { diagnostics.record(target, error); return [] }
        guard let enumerator = fileManager.enumerator(
            at: target,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { url, error in self.diagnostics.record(url, error); return true }
        ) else { return [] }
        
        var count = 0
        while let fileURL = enumerator.nextObject() as? URL {
            if Task.isCancelled { break }
            if SecurityGuard.excludedFromScan(fileURL, settings: SettingsManager.shared.settings) { enumerator.skipDescendants(); continue }
            if Task.isCancelled { break }
            count += 1
            if count % 200 == 0 {
                progress("Explorando \(fileURL.lastPathComponent)...", 0.5)
            }
            
            let resourceValues: URLResourceValues
            do { resourceValues = try fileURL.resourceValues(forKeys: Set(keys)) }
            catch { diagnostics.record(fileURL, error); continue }
            if resourceValues.isVolume == true { enumerator.skipDescendants(); continue }
            if resourceValues.isDirectory == true && DeletionScope.isManagedArea(fileURL, scanRoot: target) {
                enumerator.skipDescendants(); continue
            }
            guard resourceValues.isDirectory == false, resourceValues.isSymbolicLink != true else { continue }
            
            let size = Int64(resourceValues.totalFileAllocatedSize ?? resourceValues.fileSize ?? 0)
            if size >= minSizeBytes {
                let (isSafe, _) = SecurityGuard.validate(url: fileURL, whitelist: whitelist)
                guard isSafe else { continue }
                
                let cat = LumaLargeFileCategory.category(for: fileURL.pathExtension)
                let date = resourceValues.contentModificationDate ?? Date()
                results.append(LumaLargeFileItem(url: URL(fileURLWithPath: SecurityGuard.canonicalPath(fileURL)), size: size, category: cat, modificationDate: date))
            }
        }
        
        progress("Búsqueda completada", 1.0)
        return results.sorted { $0.size > $1.size }
    }
    
    public func delete(items: [LumaLargeFileItem]) async -> (cleanedBytes: Int64, errors: [String]) {
        let targets = items.filter { $0.isSelected }.map { FileOperationTarget(url: $0.url, size: $0.size, snapshot: $0.snapshot) }
        return FileOperations.run(targets, module: "Archivos Grandes", settings: SettingsManager.shared.settings, scope: .userFiles())
    }
}
