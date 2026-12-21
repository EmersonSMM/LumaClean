import Foundation
import AppKit

/// Nodo jerárquico de almacenamiento para visualización en Treemap y lista ordenada
public struct LumaDiskNode: Identifiable, Hashable {
    public let id: UUID
    public let snapshot: FileSnapshot?
    public let url: URL
    public let name: String
    public let sizeBytes: Int64
    public let isDirectory: Bool
    public var children: [LumaDiskNode]
    public var percentage: Double
    public let isCriticalFolder: Bool
    public let isPermissionDenied: Bool
    
    public init(
        url: URL,
        sizeBytes: Int64,
        isDirectory: Bool,
        children: [LumaDiskNode] = [],
        percentage: Double = 0.0,
        isCriticalFolder: Bool = false,
        isPermissionDenied: Bool = false
    ) {
        self.id = UUID()
        self.snapshot = try? FileSnapshot.capture(url)
        self.url = url
        self.name = url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
        self.sizeBytes = sizeBytes
        self.isDirectory = isDirectory
        self.children = children
        self.percentage = percentage
        self.isCriticalFolder = isCriticalFolder
        self.isPermissionDenied = isPermissionDenied
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
    
    public var formattedPercentage: String {
        String(format: "%.1f%%", percentage * 100.0)
    }
}

/// Puntos de inicio predefinidos para el análisis de almacenamiento
public enum DiskAnalysisPreset: String, CaseIterable, Identifiable {
    case fullVolume = "Todo el Volumen (Macintosh HD)"
    case userHome = "Carpeta de Usuario (~)"
    case systemLibraries = "Bibliotecas (/Library y ~/Library)"
    case applications = "Aplicaciones (/Applications)"
    case systemVar = "Registros y Caches (/private/var)"
    case developer = "Datos Xcode y Desarrollo"
    
    public var id: String { rawValue }
    
    public func resolveURL() -> URL {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        switch self {
        case .fullVolume:
            if fm.fileExists(atPath: "/System/Volumes/Data") {
                return URL(fileURLWithPath: "/System/Volumes/Data", isDirectory: true)
            }
            return URL(fileURLWithPath: "/", isDirectory: true)
        case .userHome:
            return home
        case .systemLibraries:
            return URL(fileURLWithPath: "/Library", isDirectory: true)
        case .applications:
            return URL(fileURLWithPath: "/Applications", isDirectory: true)
        case .systemVar:
            return URL(fileURLWithPath: "/private/var", isDirectory: true)
        case .developer:
            return home.appendingPathComponent("Library/Developer", isDirectory: true)
        }
    }
}

/// Motor de análisis integral de espacio en disco de todo el sistema
public final class DiskAnalyzerEngine {
    private let fileManager = FileManager.default
    public private(set) var unreadablePaths: [String] = []
    public let diagnostics = ScanDiagnostics()
    
    public init() {}
    
    private lazy var criticalPaths: [String] = {
        let home = fileManager.homeDirectoryForCurrentUser
        return ["Documents", "Desktop", "Pictures", "Library", "Downloads", "Movies", "Music"].map {
            SecurityGuard.canonicalPath(home.appendingPathComponent($0, isDirectory: true))
        }
    }()

    /// Comprueba si la ruta es una carpeta crítica de usuario que jamás debe eliminarse como raíz
    public func isCriticalUserFolder(url: URL) -> Bool {
        isCritical(canonical: SecurityGuard.canonicalPath(url))
    }

    private func isCritical(canonical path: String) -> Bool {
        // En "Todo el volumen" las rutas llegan con el prefijo /System/Volumes/Data; ya vienen canónicas.
        let prefix = path == "/" ? "/" : path + "/"
        return criticalPaths.contains { path == $0 || $0.hasPrefix(prefix) }
    }

    public func analyze(
        rootURL: URL? = nil,
        maxDepth: Int = 3,
        progress: @escaping (String, Double) -> Void
    ) async -> LumaDiskNode? {
        unreadablePaths = []
        diagnostics.reset()
        let root = rootURL ?? (fileManager.fileExists(atPath: "/System/Volumes/Data") ?
            URL(fileURLWithPath: "/System/Volumes/Data", isDirectory: true) :
            URL(fileURLWithPath: "/", isDirectory: true))

        var info = stat()
        let device: Int32? = lstat(root.path, &info) == 0 ? info.st_dev : nil
        let context = ScanContext(diagnostics: diagnostics, settings: SettingsManager.shared.settings, rootDevice: device)
        let result = await analyzeNode(url: root, depth: 0, maxDepth: maxDepth, context: context, progress: progress)
        unreadablePaths = diagnostics.issues.filter { $0.accessDenied }.map { $0.path }
        return Task.isCancelled ? nil : result
    }

    /// Archivos sueltos menores de este tamaño suman al total de su carpeta pero no se listan uno a uno.
    private static let minimumListedFileBytes: Int64 = 1_048_576

    private func analyzeNode(
        url: URL,
        depth: Int,
        maxDepth: Int,
        context: ScanContext,
        progress: @escaping (String, Double) -> Void
    ) async -> LumaDiskNode? {
        let path = url.path
        if Task.isCancelled || context.isExcluded(path) { return nil }
        let canonical = SecurityGuard.canonicalPath(url)
        let critical = isCritical(canonical: canonical)
        if depth <= 1 { progress("Examinando \(path)...", 0.5) }

        // Último nivel visible: se mide el contenido completo sin crear nodos.
        if depth >= maxDepth {
            let denied = context.diagnostics.issues.count
            let size = context.directorySize(path)
            let blocked = context.diagnostics.issues.count > denied && size == 0
            return LumaDiskNode(url: url, sizeBytes: size, isDirectory: true, isCriticalFolder: critical, isPermissionDenied: blocked)
        }

        var files: [LumaDiskNode] = []
        var directories: [URL] = []
        var smallFilesTotal: Int64 = 0
        let failure = BulkDirectory.read(path) { entry in
            switch entry.kind {
            case .regular:
                if entry.linkCount > 1 && !context.firstSight(device: entry.device, fileID: entry.fileID) { return }
                if entry.allocatedSize >= Self.minimumListedFileBytes {
                    files.append(LumaDiskNode(url: url.appendingPathComponent(entry.name), sizeBytes: entry.allocatedSize, isDirectory: false))
                } else {
                    smallFilesTotal += entry.allocatedSize
                }
            case .directory:
                if let root = context.rootDevice, entry.device != root { return }
                directories.append(url.appendingPathComponent(entry.name, isDirectory: true))
            default:
                return
            }
        }
        if failure != 0 {
            context.record(path: path, errno: failure)
            return LumaDiskNode(url: url, sizeBytes: 0, isDirectory: true, isCriticalFolder: critical, isPermissionDenied: failure == EPERM || failure == EACCES)
        }

        // Las subcarpetas se miden en paralelo.
        var childNodes = files
        await withTaskGroup(of: LumaDiskNode?.self) { group in
            for directory in directories {
                group.addTask { [self] in
                    await analyzeNode(url: directory, depth: depth + 1, maxDepth: maxDepth, context: context, progress: progress)
                }
            }
            for await node in group { if let node { childNodes.append(node) } }
        }
        if Task.isCancelled { return nil }

        let total = childNodes.reduce(smallFilesTotal) { $0 + $1.sizeBytes }
        if total > 0 {
            for index in childNodes.indices { childNodes[index].percentage = Double(childNodes[index].sizeBytes) / Double(total) }
        }
        return LumaDiskNode(
            url: url,
            sizeBytes: total,
            isDirectory: true,
            children: childNodes.sorted { $0.sizeBytes > $1.sizeBytes },
            percentage: 1.0,
            isCriticalFolder: critical,
            isPermissionDenied: false
        )
    }

    public func deleteItem(at url: URL, snapshot: FileSnapshot? = nil) async -> (success: Bool, message: String, sizeFreed: Int64) {
        let settings = SettingsManager.shared.settings
        let diagnostics = ScanDiagnostics()
        let size = FileInventory.size(url, diagnostics: diagnostics)
        let result = FileOperations.run([FileOperationTarget(url: url, size: size, snapshot: snapshot)], module: "Analizador de Disco", settings: settings, scope: .userFiles())
        return (result.errors.isEmpty, result.errors.isEmpty ? (settings.dryRunMode ? "Simulación: elemento conservado" : "Elemento procesado") : result.errors.joined(separator: "\n"), result.cleanedBytes)
    }
}
