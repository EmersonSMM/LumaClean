import Foundation
import CryptoKit

/// Representa una copia de un archivo duplicado
public struct DuplicateItem: Identifiable, Hashable {
    public let id: UUID
    public let url: URL
    public let name: String
    public let path: String
    public let size: Int64
    public let modificationDate: Date
    public var isSelected: Bool
    public var isOriginal: Bool
    
    public init(url: URL, size: Int64, modificationDate: Date, isSelected: Bool = false, isOriginal: Bool = false) {
        self.id = UUID()
        self.url = url
        self.name = url.lastPathComponent
        self.path = url.path
        self.size = size
        self.modificationDate = modificationDate
        self.isSelected = isSelected
        self.isOriginal = isOriginal
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

/// Grupo de archivos idénticos (mismo contenido)
public struct DuplicateGroup: Identifiable {
    public let id: String // Hash SHA-256
    public let fileName: String
    public let fileSize: Int64
    public var items: [DuplicateItem]
    
    public init(hash: String, fileName: String, fileSize: Int64, items: [DuplicateItem]) {
        self.id = hash
        self.fileName = fileName
        self.fileSize = fileSize
        self.items = items
    }
    
    public var totalWastedSize: Int64 {
        // Todo duplicado seleccionado o por encima de 1 copia es espacio recuperable
        let selectedCount = items.filter { $0.isSelected }.count
        return fileSize * Int64(selectedCount)
    }
    
    public var formattedWastedSize: String {
        ByteCountFormatter.string(fromByteCount: totalWastedSize, countStyle: .file)
    }
}

/// Motor de detección de archivos duplicados con algoritmo de hash por etapas
public final class DuplicateFinder {
    private let fileManager = FileManager.default
    
    public init() {}
    
    /// Escanea un directorio en busca de archivos duplicados
    public func scan(
        in rootURL: URL? = nil,
        minSizeBytes: Int64 = 1024, // Ignorar archivos < 1KB
        progressHandler: @escaping (String, Double) -> Void
    ) async -> [DuplicateGroup] {
        let target = rootURL ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)
        
        progressHandler("Fase 1/3: Recopilando archivos por tamaño...", 0.1)
        
        // 1. Agrupar por tamaño exacto
        let sizeGroups = collectFilesBySize(at: target, minSize: minSizeBytes)
        let candidateGroups = sizeGroups.filter { $0.value.count > 1 }
        
        if candidateGroups.isEmpty {
            progressHandler("No se encontraron candidatos duplicados", 1.0)
            return []
        }
        
        progressHandler("Fase 2/3: Comparando cabeceras de archivos...", 0.4)
        
        // 2. Hash parcial de los primeros 4KB
        var partialHashGroups: [String: [(URL, Int64, Date)]] = [:]
        for (_, files) in candidateGroups {
            for (fileURL, size, date) in files {
                if let partialHash = computeChunkHash(of: fileURL, maxBytes: 4096) {
                    let key = "\(size)_\(partialHash)"
                    partialHashGroups[key, default: []].append((fileURL, size, date))
                }
            }
        }
        
        let partialCandidates = partialHashGroups.filter { $0.value.count > 1 }
        
        progressHandler("Fase 3/3: Verificando coincidencia exacta de SHA-256...", 0.7)
        
        // 3. Hash SHA-256 completo para confirmación infalible
        var fullHashGroups: [String: [DuplicateItem]] = [:]
        
        for (_, files) in partialCandidates {
            for (index, (fileURL, size, date)) in files.enumerated() {
                if let fullHash = computeFullHash(of: fileURL) {
                    // El primer elemento se marca como original, los siguientes se pre-seleccionan como duplicados
                    let isOriginal = index == 0
                    let item = DuplicateItem(
                        url: fileURL,
                        size: size,
                        modificationDate: date,
                        isSelected: !isOriginal,
                        isOriginal: isOriginal
                    )
                    fullHashGroups[fullHash, default: []].append(item)
                }
            }
        }
        
        // Convertir en grupos de duplicados
        var resultGroups: [DuplicateGroup] = []
        for (hash, items) in fullHashGroups where items.count > 1 {
            if let first = items.first {
                resultGroups.append(DuplicateGroup(
                    hash: hash,
                    fileName: first.name,
                    fileSize: first.size,
                    items: items
                ))
            }
        }
        
        progressHandler("Detección de duplicados finalizada", 1.0)
        return resultGroups.sorted { $0.totalWastedSize > $1.totalWastedSize }
    }
    
    private func collectFilesBySize(at target: URL, minSize: Int64) -> [Int64: [(URL, Int64, Date)]] {
        var groups: [Int64: [(URL, Int64, Date)]] = [:]
        let keys: [URLResourceKey] = [.fileSizeKey, .isDirectoryKey, .contentModificationDateKey]
        
        guard let enumerator = fileManager.enumerator(
            at: target,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: nil
        ) else { return [:] }
        
        while let fileURL = enumerator.nextObject() as? URL {
            guard let values = try? fileURL.resourceValues(forKeys: Set(keys)),
                  values.isDirectory == false,
                  let size = values.fileSize,
                  Int64(size) >= minSize else { continue }
            
            let date = values.contentModificationDate ?? Date()
            groups[Int64(size), default: []].append((fileURL, Int64(size), date))
        }
        
        return groups
    }
    
    private func computeChunkHash(of url: URL, maxBytes: Int) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        
        let data = handle.readData(ofLength: maxBytes)
        let hash = Insecure.MD5.hash(data: data)
        return hash.map { String(format: "%02hhx", $0) }.joined()
    }
    
    private func computeFullHash(of url: URL) -> String? {
        guard let data = try? Data(contentsOf: url, options: .alwaysMapped) else { return nil }
        let hash = SHA256.hash(data: data)
        return hash.map { String(format: "%02hhx", $0) }.joined()
    }
    
    /// Elimina las copias duplicadas seleccionadas
    public func delete(items: [DuplicateItem]) async -> (cleanedBytes: Int64, errors: [String]) {
        var cleanedBytes: Int64 = 0
        var errors: [String] = []
        
        for item in items where item.isSelected && !item.isOriginal {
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
