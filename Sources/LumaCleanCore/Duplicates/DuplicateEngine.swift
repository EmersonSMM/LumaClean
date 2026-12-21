import Foundation
import CryptoKit
import Darwin

/// Estrategia de sugerencia de duplicados
public enum DuplicateKeepStrategy: String, CaseIterable, Identifiable {
    case keepOldest = "Conservar más antiguo"
    case keepNewest = "Conservar más reciente"
    case keepShortestPath = "Conservar ruta más corta"
    
    public var id: String { rawValue }
}

/// Representa una copia de un archivo duplicado
public struct LumaDuplicateItem: Identifiable, Hashable {
    public let id: UUID
    public let snapshot: FileSnapshot?
    public let url: URL
    public let name: String
    public let path: String
    public let size: Int64
    public let modificationDate: Date
    public let inode: UInt64
    public var isSelected: Bool
    public var isOriginal: Bool
    
    public init(
        url: URL,
        size: Int64,
        modificationDate: Date,
        inode: UInt64,
        isSelected: Bool = false,
        isOriginal: Bool = false
    ) {
        self.id = UUID()
        self.snapshot = try? FileSnapshot.capture(url)
        self.url = url
        self.name = url.lastPathComponent
        self.path = url.path
        self.size = size
        self.modificationDate = modificationDate
        self.inode = inode
        self.isSelected = isSelected
        self.isOriginal = isOriginal
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
    
    public var formattedDate: String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: modificationDate)
    }
}

/// Clúster de archivos con huella de contenido idéntica (bit a bit)
public struct LumaDuplicateGroup: Identifiable {
    public let id: String // Hash SHA-256 completo
    public let fileSize: Int64
    public var items: [LumaDuplicateItem]
    
    public init(hash: String, fileSize: Int64, items: [LumaDuplicateItem]) {
        self.id = hash
        self.fileSize = fileSize
        self.items = items
    }
    
    public var shortHash: String {
        if id.count >= 12 {
            let start = id.prefix(6)
            let end = id.suffix(6)
            return "\(start)...\(end)"
        }
        return id
    }
    
    /// Espacio que ocupan las copias sobrantes, estén o no marcadas.
    public var totalWastedSize: Int64 { fileSize * Int64(max(0, items.count - 1)) }
    public var selectedSize: Int64 { fileSize * Int64(items.filter { $0.isSelected }.count) }
    
    public var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
    }
    
    public var formattedWastedSize: String {
        ByteCountFormatter.string(fromByteCount: totalWastedSize, countStyle: .file)
    }
    
    /// Regla Invariante de Seguridad: Comprueba si se puede seleccionar un elemento sin dejar el grupo vacío
    public func canSelect(item: LumaDuplicateItem) -> Bool {
        if item.isOriginal { return false }
        let selectedCount = items.filter { $0.isSelected }.count
        return selectedCount < items.count - 1
    }
    
    /// Marca todas las copias salvo la conservada. Solo por acción explícita del usuario.
    public mutating func selectCopies() {
        for i in items.indices { items[i].isSelected = !items[i].isOriginal }
    }

    /// Elige qué copia se conserva. Deja la selección vacía.
    public mutating func applyStrategy(_ strategy: DuplicateKeepStrategy) {
        guard items.count > 1 else { return }
        
        var originalIndex = 0
        switch strategy {
        case .keepOldest:
            var oldestDate = items[0].modificationDate
            for (idx, it) in items.enumerated() {
                if it.modificationDate < oldestDate {
                    oldestDate = it.modificationDate
                    originalIndex = idx
                }
            }
        case .keepNewest:
            var newestDate = items[0].modificationDate
            for (idx, it) in items.enumerated() {
                if it.modificationDate > newestDate {
                    newestDate = it.modificationDate
                    originalIndex = idx
                }
            }
        case .keepShortestPath:
            var shortest = items[0].path.count
            for (idx, it) in items.enumerated() {
                if it.path.count < shortest {
                    shortest = it.path.count
                    originalIndex = idx
                }
            }
        }
        
        for i in 0..<items.count {
            let isOrig = (i == originalIndex)
            items[i].isOriginal = isOrig
            items[i].isSelected = false
        }
    }
}

/// Motor de detección de duplicados por huella de contenido (no por nombre)
public final class DuplicateEngine {
    private let fileManager = FileManager.default
    public let diagnostics = ScanDiagnostics()
    
    public init() {}
    
    public func scan(
        in rootURL: URL? = nil,
        minSizeBytes: Int64 = 1024,
        progress: @escaping (String, Double) -> Void
    ) async -> [LumaDuplicateGroup] {
        diagnostics.reset()
        let target = rootURL ?? SystemMetrics.defaultScanRoot
        
        progress("Fase 1/3: Agrupando por tamaño e inodo...", 0.1)
        let sizeGroups = collectFilesBySizeAndInode(at: target, minSize: minSizeBytes)
        let candidateGroups = sizeGroups.filter { $0.value.count > 1 }
        
        if candidateGroups.isEmpty {
            progress("No se detectaron duplicados", 1.0)
            return []
        }
        
        progress("Fase 2/3: Huella parcial (inicio, medio, fin)...", 0.4)
        var partialHashGroups: [String: [(URL, Int64, Date, UInt64)]] = [:]
        
        for (_, files) in candidateGroups {
            if Task.isCancelled { break }
            for (fileURL, size, date, ino) in files {
                if let partialHash = computeThreePointHash(of: fileURL, size: size) {
                    let key = "\(size)_\(partialHash)"
                    partialHashGroups[key, default: []].append((fileURL, size, date, ino))
                }
            }
        }
        
        let partialCandidates = partialHashGroups.filter { $0.value.count > 1 }
        
        progress("Fase 3/3: Huella completa SHA-256...", 0.7)
        var fullHashGroups: [String: [LumaDuplicateItem]] = [:]
        
        for (_, files) in partialCandidates {
            if Task.isCancelled { break }
            // Ordenar por fecha más antigua para que el primero sea el original por defecto
            let sortedFiles = files.sorted { $0.2 < $1.2 }
            
            for (index, (fileURL, size, date, ino)) in sortedFiles.enumerated() {
                if let fullHash = computeFullHash(of: fileURL) {
                    let isOriginal = (index == 0)
                    let item = LumaDuplicateItem(
                        url: fileURL,
                        size: size,
                        modificationDate: date,
                        inode: ino,
                        isSelected: false,
                        isOriginal: isOriginal
                    )
                    fullHashGroups[fullHash, default: []].append(item)
                }
            }
        }
        
        var resultGroups: [LumaDuplicateGroup] = []
        for (hash, items) in fullHashGroups where items.count > 1 {
            if let first = items.first {
                var group = LumaDuplicateGroup(hash: hash, fileSize: first.size, items: items)
                // Cada grupo SHA-256 necesita su propia copia preservada.
                group.applyStrategy(.keepOldest)
                resultGroups.append(group)
            }
        }
        
        progress("Detección de duplicados finalizada", 1.0)
        return resultGroups.sorted { $0.totalWastedSize > $1.totalWastedSize }
    }
    
    /// Recolecta archivos excluyendo symlinks y deduplicando hardlinks al mismo inodo
    private func collectFilesBySizeAndInode(at target: URL, minSize: Int64) -> [Int64: [(URL, Int64, Date, UInt64)]] {
        var groups: [Int64: [(URL, Int64, Date, UInt64)]] = [:]
        var seenInodes: Set<String> = []
        
        let keys: [URLResourceKey] = [.fileSizeKey, .isDirectoryKey, .contentModificationDateKey, .isSymbolicLinkKey, .isVolumeKey]
        
        if SecurityGuard.excludedFromScan(target, settings: SettingsManager.shared.settings) { return [:] }
        do { _ = try fileManager.contentsOfDirectory(at: target, includingPropertiesForKeys: nil) }
        catch { diagnostics.record(target, error); return [:] }
        guard let enumerator = fileManager.enumerator(
            at: target,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants],
            errorHandler: { url, error in self.diagnostics.record(url, error); return true }
        ) else { return [:] }
        
        while let fileURL = enumerator.nextObject() as? URL {
            if Task.isCancelled { break }
            if SecurityGuard.excludedFromScan(fileURL, settings: SettingsManager.shared.settings) { enumerator.skipDescendants(); continue }
            let values: URLResourceValues
            do { values = try fileURL.resourceValues(forKeys: Set(keys)) }
            catch { diagnostics.record(fileURL, error); continue }
            if values.isVolume == true { enumerator.skipDescendants(); continue }
            if values.isDirectory == true && DeletionScope.isManagedArea(fileURL, scanRoot: target) {
                enumerator.skipDescendants(); continue
            }
            guard values.isDirectory == false,
                  values.isSymbolicLink == false,
                  let size = values.fileSize,
                  Int64(size) >= minSize else { continue }
            
            // Obtener inodo real mediante stat
            var statBuf = stat()
            if lstat(fileURL.path, &statBuf) == 0 {
                let ino = UInt64(statBuf.st_ino)
                // Si ya vimos este inodo en el mismo dispositivo, es un hardlink: se ignora
                let identity = "\(statBuf.st_dev):\(ino)"
                if seenInodes.contains(identity) {
                    continue
                }
                seenInodes.insert(identity)
                
                let date = values.contentModificationDate ?? Date()
                let visibleURL = URL(fileURLWithPath: SecurityGuard.canonicalPath(fileURL))
                groups[Int64(size), default: []].append((visibleURL, Int64(size), date, ino))
            }
        }
        
        return groups
    }
    
    private func computeThreePointHash(of url: URL, size: Int64) -> String? {
        do {
            let before = try FileSnapshot.capture(url)
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            var data = Data()
            for offset in Set([Int64(0), max(0, size / 2), max(0, size - 4096)]).sorted() {
                try handle.seek(toOffset: UInt64(offset))
                data.append(try handle.read(upToCount: 4096) ?? Data())
            }
            guard try FileSnapshot.capture(url) == before else { throw FileOperationError.rejected("El archivo cambió mientras se calculaba su huella") }
            return SHA256.hash(data: data).map { String(format: "%02hhx", $0) }.joined()
        } catch { diagnostics.record(url, error); return nil }
    }

    /// Lectura acotada en memoria y verificación de identidad antes/después.
    private func fullHash(of url: URL, expected: FileSnapshot?) throws -> String {
        guard let expected, try FileSnapshot.capture(url) == expected else { throw FileOperationError.rejected("El archivo cambió o ya no existe: \(url.path)") }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var info = stat()
        guard fstat(handle.fileDescriptor, &info) == 0, info.st_dev == expected.device, info.st_ino == expected.inode else {
            throw FileOperationError.rejected("El archivo fue sustituido: \(url.path)")
        }
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 1024 * 1024), !chunk.isEmpty {
            if Task.isCancelled { throw CancellationError() }
            hash.update(data: chunk)
        }
        guard try FileSnapshot.capture(url) == expected else { throw FileOperationError.rejected("El archivo cambió durante la lectura: \(url.path)") }
        return hash.finalize().map { String(format: "%02hhx", $0) }.joined()
    }

    private func computeFullHash(of url: URL) -> String? {
        do { return try fullHash(of: url, expected: FileSnapshot.capture(url)) }
        catch { diagnostics.record(url, error); return nil }
    }

    public func delete(groups: [LumaDuplicateGroup]) async -> (cleanedBytes: Int64, errors: [String]) {
        let settings = SettingsManager.shared.settings
        var total: Int64 = 0
        var errors: [String] = []
        var processed = Set<String>()
        for group in groups {
            guard let original = group.items.first(where: { $0.isOriginal && !$0.isSelected }) else {
                errors.append("Grupo omitido: falta una copia original sin seleccionar."); continue
            }
            for item in group.items where item.isSelected && !item.isOriginal {
                if Task.isCancelled { errors.append("Operación cancelada"); return (total, errors) }
                guard processed.insert(item.url.standardizedFileURL.path).inserted else { continue }
                do {
                    guard item.url.resolvingSymlinksInPath() != original.url.resolvingSymlinksInPath(),
                          try fullHash(of: original.url, expected: original.snapshot) == group.id,
                          try fullHash(of: item.url, expected: item.snapshot) == group.id else {
                        throw FileOperationError.rejected("Las copias ya no coinciden. Vuelve a escanear.")
                    }
                    let result = FileOperations.run([FileOperationTarget(url: item.url, size: item.size, snapshot: item.snapshot)], module: "Duplicados", settings: settings, scope: .userFiles())
                    total += result.cleanedBytes; errors += result.errors
                } catch {
                    let message = "\(item.url.path): \(error.localizedDescription)"
                    errors.append(message)
                    AuditLogger.shared.log(module: "Duplicados", filePath: item.url.path, sizeBytes: 0, action: "RevalidationFailed", success: false, message: message)
                }
            }
        }
        return (total, errors)
    }

    @available(*, deprecated, message: "Usa delete(groups:) para verificar la copia conservada y el SHA-256")
    public func delete(items: [LumaDuplicateItem]) async -> (cleanedBytes: Int64, errors: [String]) {
        (0, ["La eliminación de duplicados requiere el grupo completo y su huella. Vuelve a escanear."])
    }
}
