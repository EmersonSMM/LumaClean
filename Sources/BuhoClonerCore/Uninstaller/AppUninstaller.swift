import Foundation
import AppKit

/// Tipo de archivo asociado a una aplicación
public enum AppFileType: String, CaseIterable, Identifiable {
    case binary = "Aplicación Principal"
    case applicationSupport = "Application Support"
    case caches = "Cachés"
    case preferences = "Preferencias (.plist)"
    case containers = "Contenedores Sandbox"
    case savedState = "Estado Guardado"
    case logs = "Registros"
    case webKit = "Almacenamiento WebKit"
    case other = "Otros Archivos"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .binary: return "app.badge"
        case .applicationSupport: return "folder.badge.gearshape"
        case .caches: return "bolt.horizontal.circle"
        case .preferences: return "switch.2"
        case .containers: return "shippingbox"
        case .savedState: return "clock.arrow.circlepath"
        case .logs: return "doc.text"
        case .webKit: return "safari"
        case .other: return "doc"
        }
    }
}

/// Elemento de archivo individual perteneciente a una aplicación
public struct AppRelatedFile: Identifiable, Hashable {
    public let id: UUID
    public let url: URL
    public let name: String
    public let size: Int64
    public let type: AppFileType
    public var isSelected: Bool
    
    public init(url: URL, size: Int64, type: AppFileType, isSelected: Bool = true) {
        self.id = UUID()
        self.url = url
        self.name = url.lastPathComponent
        self.size = size
        self.type = type
        self.isSelected = isSelected
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

/// Representa una aplicación completa descubierta con todos sus archivos asociados
public struct InstalledAppInfo: Identifiable, Hashable {
    public let id: String // Bundle Identifier
    public let name: String
    public let bundleURL: URL
    public let version: String
    public var relatedFiles: [AppRelatedFile]
    public var isSelected: Bool
    
    public static func == (lhs: InstalledAppInfo, rhs: InstalledAppInfo) -> Bool {
        lhs.id == rhs.id
    }
    
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    public init(
        bundleIdentifier: String,
        name: String,
        bundleURL: URL,
        version: String,
        relatedFiles: [AppRelatedFile],
        isSelected: Bool = false
    ) {
        self.id = bundleIdentifier
        self.name = name
        self.bundleURL = bundleURL
        self.version = version
        self.relatedFiles = relatedFiles
        self.isSelected = isSelected
    }
    
    public var totalSize: Int64 {
        relatedFiles.reduce(0) { $0 + $1.size }
    }
    
    public var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }
}

/// Motor de descubrimiento y desinstalación exhaustiva de aplicaciones
public final class AppUninstaller {
    private let fileManager = FileManager.default
    private let junkCleaner = JunkCleaner()
    
    public init() {}
    
    /// Descubre aplicaciones instaladas y sus dependencias residuales
    public func scanInstalledApps(progressHandler: @escaping (String, Double) -> Void) async -> [InstalledAppInfo] {
        var appDirectories: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true)
        ]
        
        let userApps = fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        if fileManager.fileExists(atPath: userApps.path) {
            appDirectories.append(userApps)
        }
        
        var appURLs: [URL] = []
        for dir in appDirectories {
            if let contents = try? fileManager.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                for item in contents where item.pathExtension == "app" {
                    appURLs.append(item)
                }
            }
        }
        
        var apps: [InstalledAppInfo] = []
        let total = Double(appURLs.count)
        
        for (index, appURL) in appURLs.enumerated() {
            let progress = total > 0 ? Double(index) / total : 0
            progressHandler("Analizando \(appURL.deletingPathExtension().lastPathComponent)...", progress)
            
            if let appInfo = analyzeApp(at: appURL) {
                apps.append(appInfo)
            }
        }
        
        progressHandler("Análisis de aplicaciones completado", 1.0)
        return apps.sorted { $0.totalSize > $1.totalSize }
    }
    
    private func analyzeApp(at appURL: URL) -> InstalledAppInfo? {
        guard let bundle = Bundle(url: appURL) else { return nil }
        
        let bundleID = bundle.bundleIdentifier ?? "unknown.\(appURL.deletingPathExtension().lastPathComponent)"
        let name = (bundle.infoDictionary?["CFBundleDisplayName"] as? String)
            ?? (bundle.infoDictionary?["CFBundleName"] as? String)
            ?? appURL.deletingPathExtension().lastPathComponent
        let version = (bundle.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
        
        var relatedFiles: [AppRelatedFile] = []
        
        // 1. Binario principal (.app)
        let binarySize = junkCleaner.calculateSize(of: appURL)
        relatedFiles.append(AppRelatedFile(url: appURL, size: binarySize, type: .binary, isSelected: true))
        
        // 2. Escanear rutas del usuario
        let home = fileManager.homeDirectoryForCurrentUser
        
        let pathsToCheck: [(URL, AppFileType)] = [
            (home.appendingPathComponent("Library/Application Support/\(name)"), .applicationSupport),
            (home.appendingPathComponent("Library/Application Support/\(bundleID)"), .applicationSupport),
            (home.appendingPathComponent("Library/Caches/\(bundleID)"), .caches),
            (home.appendingPathComponent("Library/Preferences/\(bundleID).plist"), .preferences),
            (home.appendingPathComponent("Library/Containers/\(bundleID)"), .containers),
            (home.appendingPathComponent("Library/Saved Application State/\(bundleID).savedState"), .savedState),
            (home.appendingPathComponent("Library/HTTPStorages/\(bundleID)"), .other),
            (home.appendingPathComponent("Library/WebKit/\(bundleID)"), .webKit),
            (home.appendingPathComponent("Library/Logs/\(name)"), .logs),
            (home.appendingPathComponent("Library/Logs/\(bundleID)"), .logs)
        ]
        
        for (path, type) in pathsToCheck {
            if fileManager.fileExists(atPath: path.path) {
                let size = junkCleaner.calculateSize(of: path)
                relatedFiles.append(AppRelatedFile(url: path, size: size, type: type, isSelected: true))
            }
        }
        
        return InstalledAppInfo(
            bundleIdentifier: bundleID,
            name: name,
            bundleURL: appURL,
            version: version,
            relatedFiles: relatedFiles
        )
    }
    
    /// Desinstala completamente la aplicación y borra sus archivos asociados
    public func uninstall(app: InstalledAppInfo) async -> (cleanedBytes: Int64, errors: [String]) {
        var cleanedBytes: Int64 = 0
        var errors: [String] = []
        
        for file in app.relatedFiles where file.isSelected {
            do {
                if fileManager.fileExists(atPath: file.url.path) {
                    try fileManager.removeItem(at: file.url)
                    cleanedBytes += file.size
                }
            } catch {
                errors.append("Error eliminando \(file.name): \(error.localizedDescription)")
            }
        }
        
        return (cleanedBytes, errors)
    }
}
