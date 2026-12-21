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
    
    /// Comprueba si la ruta es una carpeta crítica de usuario que jamás debe eliminarse como raíz
    public func isCriticalUserFolder(url: URL) -> Bool {
        let home = fileManager.homeDirectoryForCurrentUser
        let criticalPaths: [URL] = [
            home.appendingPathComponent("Documents", isDirectory: true),
            home.appendingPathComponent("Desktop", isDirectory: true),
            home.appendingPathComponent("Pictures", isDirectory: true),
            home.appendingPathComponent("Library", isDirectory: true),
            home.appendingPathComponent("Downloads", isDirectory: true),
            home.appendingPathComponent("Movies", isDirectory: true),
            home.appendingPathComponent("Music", isDirectory: true)
        ]
        
        // Rutas canónicas: en "Todo el volumen" llegan con el prefijo /System/Volumes/Data.
        let path = SecurityGuard.canonicalPath(url)
        let prefix = path == "/" ? "/" : path + "/"
        return criticalPaths.contains {
            let critical = SecurityGuard.canonicalPath($0)
            return path == critical || critical.hasPrefix(prefix)
        }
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
        
        let result = await analyzeNode(url: root, depth: 0, maxDepth: maxDepth, progress: progress)
        unreadablePaths = diagnostics.issues.map { $0.path }
        return result
    }
    
    private func analyzeNode(
        url: URL,
        depth: Int,
        maxDepth: Int,
        progress: @escaping (String, Double) -> Void
    ) async -> LumaDiskNode? {
        if Task.isCancelled || SecurityGuard.excludedFromScan(url, settings: SettingsManager.shared.settings) { return nil }
        
        let isCritical = isCriticalUserFolder(url: url)
        let values: URLResourceValues
        do { values = try url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey, .fileAllocatedSizeKey, .fileSizeKey]) }
        catch {
            diagnostics.record(url, error)
            return LumaDiskNode(url: url, sizeBytes: 0, isDirectory: true, isPermissionDenied: true)
        }
        if values.isSymbolicLink == true {
            return LumaDiskNode(url: url, sizeBytes: 0, isDirectory: false, isCriticalFolder: true)
        }
        if values.isDirectory != true {
            return LumaDiskNode(url: url, sizeBytes: Int64(values.fileAllocatedSize ?? values.fileSize ?? 0), isDirectory: false, isCriticalFolder: isCritical)
        }
        if depth <= 1 {
            progress("Examinando \(url.path)...", 0.5)
        }
        
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey, .isDirectoryKey]
        
        let contents: [URL]
        do { contents = try fileManager.contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: []) }
        catch {
            diagnostics.record(url, error)
            // Error de lectura / Permiso TCC no concedido
            let path = url.path
            unreadablePaths.append(path)
            return LumaDiskNode(
                url: url,
                sizeBytes: 0,
                isDirectory: true,
                children: [],
                percentage: 0.0,
                isCriticalFolder: isCritical,
                isPermissionDenied: true
            )
        }
        
        var childNodes: [LumaDiskNode] = []
        var totalFolderSize: Int64 = 0
        
        for item in contents {
            if Task.isCancelled { return nil }
            if depth < maxDepth {
                if let child = await analyzeNode(url: item, depth: depth + 1, maxDepth: maxDepth, progress: progress) {
                    childNodes.append(child)
                    totalFolderSize += child.sizeBytes
                }
            } else {
                totalFolderSize += FileInventory.size(item, diagnostics: diagnostics)
            }
        }
        
        if totalFolderSize > 0 {
            for i in 0..<childNodes.count {
                childNodes[i].percentage = Double(childNodes[i].sizeBytes) / Double(totalFolderSize)
            }
        }
        
        let sortedChildren = childNodes.sorted { $0.sizeBytes > $1.sizeBytes }
        return LumaDiskNode(
            url: url,
            sizeBytes: totalFolderSize,
            isDirectory: true,
            children: sortedChildren,
            percentage: 1.0,
            isCriticalFolder: isCritical,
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
