import Foundation

/// Lista de permitidos por módulo. `SecurityGuard` sigue aplicando sus bloqueos;
/// además, cada motor solo puede borrar dentro de su propio alcance.
public struct DeletionScope {
    private let predicate: (String) -> Bool
    /// Solo la Papelera puede borrar enlaces simbólicos (el enlace, nunca su destino).
    let removesLinks: Bool
    private init(removesLinks: Bool = false, _ predicate: @escaping (String) -> Bool) {
        self.removesLinks = removesLinks; self.predicate = predicate
    }

    public func allows(_ url: URL) -> Bool { predicate(SecurityGuard.itemPath(url)) }

    public static var realHome: URL { FileManager.default.homeDirectoryForCurrentUser }

    private static func paths(_ urls: [URL]) -> [String] { urls.map { SecurityGuard.canonicalPath($0) } }
    private static func isInside(_ path: String, _ root: String) -> Bool { path.hasPrefix(root + "/") }

    /// Cualquier descendiente de las raíces, nunca la raíz misma.
    public static func inside(_ roots: [URL]) -> DeletionScope {
        let roots = paths(roots)
        return DeletionScope { path in roots.contains { isInside(path, $0) } }
    }
    /// Solo hijos directos de las carpetas indicadas.
    public static func directChildren(of folders: [URL]) -> DeletionScope {
        let folders = Set(paths(folders))
        return DeletionScope { folders.contains(($0 as NSString).deletingLastPathComponent) }
    }
    /// Solo esos archivos.
    public static func exactly(_ files: [URL]) -> DeletionScope {
        let files = Set(paths(files))
        return DeletionScope { files.contains($0) }
    }
    public static func union(_ scopes: [DeletionScope]) -> DeletionScope {
        DeletionScope { path in scopes.contains { $0.predicate(path) } }
    }

    /// Carpetas cuyo contenido limpia Smart Scan.
    public static func junkRoots(_ category: LumaJunkCategory, home: URL = realHome) -> [URL] {
        func dir(_ path: String) -> URL { home.appendingPathComponent(path, isDirectory: true) }
        switch category {
        case .userCaches: return [dir("Library/Caches")]
        case .systemLogs: return [dir("Library/Logs"), URL(fileURLWithPath: "/Library/Logs/DiagnosticReports", isDirectory: true)]
        case .trash: return [dir(".Trash")]
        case .xcodeJunk: return [dir("Library/Developer/Xcode/DerivedData"), dir("Library/Developer/Xcode/Archives"),
                                 dir("Library/Developer/Xcode/iOS DeviceSupport")]
        case .mailDownloads: return [dir("Library/Containers/com.apple.mail/Data/Library/Mail Downloads"),
                                     dir("Library/Containers/com.readdle.SparkDesktop.appstore/Data/Library/Caches/Spark Desktop/messagesData"),
                                     dir("Library/Containers/com.microsoft.Outlook/Data/tmp/Outlook Temp")]
        case .browserCaches: return [dir("Library/Caches/Google/Chrome/Default/Cache"),
                                     dir("Library/Caches/BraveSoftware/Brave-Browser/Default/Cache"),
                                     dir("Library/Containers/com.apple.Safari/Data/Library/Caches"),
                                     dir("Library/Caches/Firefox/Profiles")]
        }
    }

    public static func junk(home: URL = realHome) -> DeletionScope {
        inside(LumaJunkCategory.allCases.flatMap { junkRoots($0, home: home) })
    }

    public static func uninstaller(home: URL = realHome) -> DeletionScope {
        let userLibrary = ["Application Support", "Caches", "Preferences", "Containers", "Group Containers",
                           "Saved Application State", "HTTPStorages", "WebKit", "Cookies", "Logs", "LaunchAgents"]
            .map { home.appendingPathComponent("Library/" + $0) }
        let shared = ["Application Support", "Caches", "LaunchAgents", "LaunchDaemons", "PrivilegedHelperTools"]
            .map { URL(fileURLWithPath: "/Library/" + $0) }
        let apps = [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]
        return directChildren(of: apps + userLibrary + shared)
    }

    public static func startup(home: URL = realHome) -> DeletionScope {
        directChildren(of: [home.appendingPathComponent("Library/LaunchAgents"), URL(fileURLWithPath: "/Library/LaunchAgents")])
    }

    /// Archivos personales: Archivos Grandes, Duplicados, Analizador de Disco y Triturador.
    /// Excluye `~/Library` y las carpetas ocultas del usuario, salvo lo que Smart Scan ya limpia.
    public static func userFiles(home: URL = realHome) -> DeletionScope {
        let homePath = SecurityGuard.canonicalPath(home)
        let junkScope = junk(home: home)
        let other = inside(["/Users/Shared", "/tmp"].map { URL(fileURLWithPath: $0) })
        return DeletionScope { path in
            if junkScope.predicate(path) || other.predicate(path) { return true }
            if isInside(path, homePath) {
                let first = path.dropFirst(homePath.count + 1).split(separator: "/").first.map(String.init) ?? ""
                return first != "Library" && !first.hasPrefix(".")
            }
            // Dentro de un volumen externo, pero nunca el volumen completo.
            let parts = path.split(separator: "/")
            return parts.first == "Volumes" && parts.count >= 3
        }
    }

    public static func trash(_ directories: [URL]) -> DeletionScope {
        DeletionScope(removesLinks: true, directChildren(of: directories).predicate)
    }

    /// Zonas gestionadas por macOS o por las apps: las búsquedas generales no entran en ellas,
    /// salvo que el usuario elija explícitamente una raíz que ya está dentro.
    public static func isManagedArea(_ url: URL, scanRoot: URL, home: URL = realHome) -> Bool {
        let path = SecurityGuard.canonicalPath(url)
        let root = SecurityGuard.canonicalPath(scanRoot)
        let areas = paths([home.appendingPathComponent("Library")]) +
            ["/Library", "/Applications", "/System", "/opt", "/private", "/usr"]
        return areas.contains { area in
            (path == area || isInside(path, area)) && !(root == area || isInside(root, area))
        }
    }
}
