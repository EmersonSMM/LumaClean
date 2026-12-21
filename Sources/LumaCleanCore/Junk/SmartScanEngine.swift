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
    
    private let home: URL
    public init(home: URL = DeletionScope.realHome) { self.home = home }

    /// Escanea las categorías de limpieza de forma asíncrona
    public func scan(
        progress: @escaping (String, Double) -> Void
    ) async -> [LumaJunkGroup] {
        diagnostics.reset()
        var groups: [LumaJunkGroup] = []
        let settings = SettingsManager.shared.settings
        
        let allCategories = LumaJunkCategory.allCases.filter { cat in
            settings.defaultSmartScanCategories.contains(cat.rawValue)
        }
        let total = Double(allCategories.count)
        
        for (idx, cat) in allCategories.enumerated() {
            if Task.isCancelled { break }
            let frac = total > 0 ? Double(idx) / total : 0.0
            progress("Escaneando \(cat.rawValue)...", frac)
            
            let items = await scanCategory(cat, whitelist: settings.whitelist)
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
    
    /// Cada elemento es un hijo de la carpeta de la categoría; la carpeta en sí nunca se ofrece.
    private func scanCategory(_ category: LumaJunkCategory, whitelist: [String]) async -> [LumaJunkItem] {
        var scannedItems: [LumaJunkItem] = []
        let resourceKeys: [URLResourceKey] = [.contentModificationDateKey, .isSymbolicLinkKey]
        // Solo las cachés grandes merecen aparecer una a una.
        let threshold: Int64 = category == .userCaches || category == .xcodeJunk ? 1024 * 1024 : 0

        for target in DeletionScope.junkRoots(category, home: home) {
            if SecurityGuard.excludedFromScan(target, settings: SettingsManager.shared.settings) { continue }
            // Sin permiso de escritura (p. ej. /Library/Logs) no se ofrece: solo daría errores.
            if fileManager.fileExists(atPath: target.path) && !fileManager.isWritableFile(atPath: target.path) { continue }
            do {
                let contents = try fileManager.contentsOfDirectory(at: target, includingPropertiesForKeys: resourceKeys, options: [])
                for item in contents {
                    if Task.isCancelled { break }
                    if SecurityGuard.excludedFromScan(item, settings: SettingsManager.shared.settings) { continue }
                    let values = try? item.resourceValues(forKeys: Set(resourceKeys))
                    if values?.isSymbolicLink == true { continue }
                    guard SecurityGuard.validate(url: item, whitelist: whitelist).isSafe else { continue }

                    let size = calculateSize(of: item)
                    guard size > threshold || category == .trash else { continue }
                    let keep = category == .trash || category == .mailDownloads || item.path.contains("/Archives/")
                    scannedItems.append(LumaJunkItem(url: item, size: size, category: category,
                                                     modificationDate: values?.contentModificationDate ?? Date(), isSelected: !keep))
                }
            } catch { diagnostics.record(target, error, optional: true) }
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
            let result = FileOperations.run([FileOperationTarget(url: item.url, size: item.size, snapshot: item.snapshot)], module: "SmartScan", settings: settings, scope: .junk(home: home), permanently: item.category == .trash)
            bytes += result.cleanedBytes; errors += result.errors
        }
        let observed = volumes.reduce(Int64(0)) { value, entry in
            value + max(0, SystemMetrics.shared.getVolumeFreeBytes(for: entry.value) - (before[entry.key] ?? 0))
        }
        return (bytes, settings.dryRunMode || settings.useTrash ? 0 : observed, errors)
    }
}
