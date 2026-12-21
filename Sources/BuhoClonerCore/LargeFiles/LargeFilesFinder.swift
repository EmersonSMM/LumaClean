import Foundation

/// Tipos de archivos grandes
public enum LargeFileCategory: String, CaseIterable, Identifiable {
    case all = "Todos"
    case video = "Vídeos"
    case audio = "Audio"
    case archive = "Comprimidos"
    case document = "Documentos"
    case other = "Otros"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .video: return "video"
        case .audio: return "music.note"
        case .archive: return "archivebox"
        case .document: return "doc.richtext"
        case .other: return "questionmark.folder"
        }
    }
    
    public static func category(for extensionString: String) -> LargeFileCategory {
        let ext = extensionString.lowercased()
        switch ext {
        case "mp4", "mov", "mkv", "avi", "webm", "m4v", "wmv", "flv":
            return .video
        case "mp3", "wav", "flac", "aac", "m4a", "aiff", "ogg":
            return .audio
        case "zip", "dmg", "pkg", "iso", "tar", "gz", "7z", "rar", "bz2":
            return .archive
        case "pdf", "docx", "xlsx", "pptx", "pages", "numbers", "key", "csv", "txt":
            return .document
        default:
            return .other
        }
    }
}

/// Elemento de archivo grande
public struct LargeFileItem: Identifiable, Hashable {
    public let id: UUID
    public let url: URL
    public let name: String
    public let size: Int64
    public let category: LargeFileCategory
    public let modificationDate: Date
    public var isSelected: Bool
    
    public init(url: URL, size: Int64, category: LargeFileCategory, modificationDate: Date, isSelected: Bool = false) {
        self.id = UUID()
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
}

/// Motor de búsqueda y gestión de archivos grandes
public final class LargeFilesFinder {
    private let fileManager = FileManager.default
    
    public init() {}
    
    /// Escanea archivos grandes en el directorio seleccionado
    public func scan(
        in rootURL: URL? = nil,
        minSizeBytes: Int64 = 50 * 1024 * 1024, // 50 MB por defecto
        progressHandler: @escaping (String, Double) -> Void
    ) async -> [LargeFileItem] {
        let target = rootURL ?? fileManager.homeDirectoryForCurrentUser
        var results: [LargeFileItem] = []
        
        let keys: [URLResourceKey] = [.fileSizeKey, .totalFileAllocatedSizeKey, .isDirectoryKey, .contentModificationDateKey]
        guard let enumerator = fileManager.enumerator(
            at: target,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else { return [] }
        
        var count = 0
        while let fileURL = enumerator.nextObject() as? URL {
            count += 1
            if count % 200 == 0 {
                progressHandler("Explorando \(fileURL.lastPathComponent)...", 0.5)
            }
            
            guard let resourceValues = try? fileURL.resourceValues(forKeys: Set(keys)),
                  resourceValues.isDirectory == false else {
                continue
            }
            
            let size = Int64(resourceValues.totalFileAllocatedSize ?? resourceValues.fileSize ?? 0)
            if size >= minSizeBytes {
                let category = LargeFileCategory.category(for: fileURL.pathExtension)
                let date = resourceValues.contentModificationDate ?? Date()
                results.append(LargeFileItem(url: fileURL, size: size, category: category, modificationDate: date))
            }
        }
        
        progressHandler("Búsqueda completada", 1.0)
        return results.sorted { $0.size > $1.size }
    }
    
    /// Elimina los archivos seleccionados
    public func delete(items: [LargeFileItem]) async -> (cleanedBytes: Int64, errors: [String]) {
        var cleanedBytes: Int64 = 0
        var errors: [String] = []
        
        for item in items where item.isSelected {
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
