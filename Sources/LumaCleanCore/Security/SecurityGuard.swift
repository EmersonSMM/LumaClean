import Foundation

/// Sistema de protección y verificación de salvaguardas obligatorias para operaciones destructivas
public enum SecurityGuard {
    
    /// Lista de directorios del sistema de archivos estrictamente prohibidos (SIP / Sistema raíz)
    public static let blacklistedPrefixes: [String] = [
        "/System",
        "/usr",
        "/bin",
        "/sbin",
        "/var",
        "/private/var",
        "/private/etc",
        "/etc",
        "/Library/Apple",
        "/Library/Preferences/Logging",
        "/Library/Security",
        "/Library/SystemExtensions",
        "/Library/CoreServices",
        "/Library/Frameworks",
        "/Library/Extensions",
        "/Library/KernelExtensions"
    ]
    
    /// Aplicaciones esenciales de Apple que jamás deben ser desinstaladas o eliminadas
    public static let protectedAppleApps: Set<String> = [
        "Safari.app",
        "Mail.app",
        "App Store.app",
        "System Settings.app",
        "System Preferences.app",
        "Finder.app",
        "Music.app",
        "Photos.app",
        "Messages.app",
        "FaceTime.app",
        "Calendar.app",
        "Contacts.app",
        "Reminders.app",
        "Notes.app",
        "Maps.app",
        "News.app",
        "Podcasts.app",
        "TV.app",
        "Books.app",
        "Shortcuts.app",
        "TextEdit.app",
        "Preview.app",
        "Calculator.app",
        "Terminal.app",
        "Activity Monitor.app",
        "Disk Utility.app",
        "Console.app",
        "Keychain Access.app"
    ]
    
    /// Lista de rutas de usuario protegidas que jamás deben eliminarse
    public static var userProtectedPaths: [String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return [
            // Carpetas personales raíz
            "\(home)/Documents",
            "\(home)/Desktop",
            "\(home)/Pictures",
            "\(home)/Music",
            "\(home)/Movies",
            "\(home)/Downloads",
            "\(home)/Library/Mobile Documents", // iCloud Drive
            // Seguridad e identidad
            "\(home)/.ssh",
            "\(home)/.gnupg",
            "\(home)/.aws",
            "\(home)/.config",
            "\(home)/.kube",
            "\(home)/.docker",
            "\(home)/Library/Mail",
            "\(home)/Library/Safari",
            "\(home)/.zshrc",
            "\(home)/.bashrc",
            "\(home)/.profile",
            "\(home)/Library/Keychains",
            "\(home)/Library/Accounts",
            "\(home)/Library/Messages",
            "\(home)/Library/Photos"
        ]
    }
    
    /// Carpetas que organizan el sistema: se puede limpiar su contenido, nunca la carpeta entera.
    private static var structuralFolders: Set<String> {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let user = ["Application Support", "Application Scripts", "Caches", "Containers", "Group Containers",
                    "Preferences", "Logs", "LaunchAgents", "Developer", "Developer/Xcode", "Saved Application State",
                    "HTTPStorages", "WebKit", "Cookies"].map { "\(home)/Library/\($0)" }
        let shared = ["Application Support", "Caches", "Preferences", "Logs", "Logs/DiagnosticReports",
                      "LaunchAgents", "LaunchDaemons", "PrivilegedHelperTools"].map { "/Library/\($0)" }
        return Set(user + shared + ["\(home)/.Trash", "\(home)/Applications", "/Applications/Utilities", "/Users/Shared"])
    }

    /// La raíz de datos APFS y sus firmlinks visibles representan los mismos archivos.
    public static func canonicalPath(_ url: URL) -> String {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        let data = "/System/Volumes/Data"
        if path == data { return "/" }
        if path.hasPrefix(data + "/") { return String(path.dropFirst(data.count)) }
        return path
    }

    public static func isSymbolicLink(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 && info.st_mode & S_IFMT == S_IFLNK
    }

    /// Ruta del elemento en sí: si es un enlace, donde está el enlace y no su destino.
    public static func itemPath(_ url: URL) -> String {
        guard isSymbolicLink(url) else { return canonicalPath(url) }
        return (canonicalPath(url.deletingLastPathComponent()) as NSString).appendingPathComponent(url.lastPathComponent)
    }

    /// Exclusiones aplicadas al enlace; su destino no se toca al borrarlo.
    public static func isExcludedLink(_ url: URL, list: [String]) -> Bool {
        let paths = [url.standardizedFileURL.path, itemPath(url)]
        return list.contains { item in
            let expanded = (item.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).expandingTildeInPath
            guard !expanded.isEmpty else { return false }
            guard expanded.hasPrefix("/") else {
                return paths.contains { $0.split(separator: "/").contains(Substring(expanded)) }
            }
            let entry = URL(fileURLWithPath: expanded)
            return [entry.standardizedFileURL.path, itemPath(entry)].contains { excluded in
                paths.contains { $0 == excluded || $0.hasPrefix(excluded + "/") }
            }
        }
    }

    /// Comprueba si una URL corresponde a una aplicación protegida de Apple
    public static func isAppleSystemApp(url: URL) -> Bool {
        let path = canonicalPath(url)
        if path.hasPrefix("/System/Applications") || path.hasPrefix("/System/Library") {
            return true
        }
        let appName = path.split(separator: "/").dropFirst().first.map(String.init) ?? ""
        if protectedAppleApps.contains(appName) && path.hasPrefix("/Applications/") {
            return true
        }
        return false
    }
    
    /// Exclusiones de lectura: no bloquea los ancestros necesarios para llegar a otras carpetas.
    public static func excludedFromScan(_ url: URL, settings: LumaCleanSettings) -> Bool {
        let paths = [url.standardizedFileURL.path, canonicalPath(url)]
        return (settings.whitelist + settings.excludedVolumes).contains { item in
            let expanded = (item.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).expandingTildeInPath
            guard !expanded.isEmpty else { return false }
            if expanded.hasPrefix("/") {
                let excluded = canonicalPath(URL(fileURLWithPath: expanded))
                return paths.contains { $0 == excluded || $0.hasPrefix(excluded + "/") }
            }
            return !expanded.contains("/") && paths.contains { $0.split(separator: "/").contains(Substring(expanded)) }
        }
    }

    /// Valida si una ruta es completamente segura para su eliminación o modificación
    /// - Parameter url: La URL del archivo o carpeta a verificar
    /// - Parameter whitelist: Lista de rutas o nombres excluidos por el usuario
    /// - Returns: Tupla (isSafe: Bool, reason: String?)
    public static func validate(url: URL, whitelist: [String] = []) -> (isSafe: Bool, reason: String?) {
        // 1. Resolver enlaces simbólicos para obtener la ruta canónica real
        let canonicalURL = url.resolvingSymlinksInPath()
        let path = canonicalPath(canonicalURL)
        
        // 2. Verificar si es raíz del sistema o vacía
        if path == "/" || path.isEmpty {
            return (false, "No se permite manipular la raíz del sistema de archivos.")
        }
        
        // 3. Verificar si es la carpeta Home completa o /Users
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home || path == "/Users" || home.hasPrefix(path + "/") {
            return (false, "No se permite eliminar el directorio principal de usuario.")
        }
        
        if ["/Applications", "/Volumes"].contains(path) {
            return (false, "No se permite eliminar un directorio raíz de aplicaciones o volúmenes.")
        }

        let parts = path.split(separator: "/")
        if structuralFolders.contains(path) || (parts.first == "Volumes" && parts.count == 2) {
            return (false, "Es una carpeta estructural o un volumen completo; solo se puede limpiar su contenido.")
        }

        // 4. Verificar aplicaciones protegidas de Apple
        if isAppleSystemApp(url: canonicalURL) {
            return (false, "Aplicación protegida del sistema Apple: \(url.lastPathComponent)")
        }
        
        // 5. Verificar lista negra del sistema operativo (SIP y rutas esenciales)
        for prefix in blacklistedPrefixes {
            if path == prefix || path.hasPrefix(prefix + "/") || prefix.hasPrefix(path + "/") {
                return (false, "Ruta protegida del sistema operativo: \(prefix)")
            }
        }
        
        // 6. Verificar carpetas personales raíz y archivos de seguridad del usuario
        // Única excepción dentro de ~/Library/Safari: el historial, que limpia Privacidad.
        let safariHistory = ["", "-wal", "-shm", "-journal"].map { "\(home)/Library/Safari/History.db" + $0 }
        for protectedPath in userProtectedPaths where !(safariHistory.contains(path) && protectedPath == "\(home)/Library/Safari") {
            // No permitir borrar la carpeta raíz protegida en sí misma
            let protectedPath = URL(fileURLWithPath: protectedPath).resolvingSymlinksInPath().path
            let personalRoots = ["Documents", "Desktop", "Pictures", "Music", "Movies", "Downloads"]
                .map { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent($0).resolvingSymlinksInPath().path }
            if path == protectedPath || protectedPath.hasPrefix(path + "/") ||
                (!personalRoots.contains(protectedPath) && path.hasPrefix(protectedPath + "/")) {
                return (false, "Carpeta personal protegida del usuario: \(protectedPath)")
            }
        }
        
        // 7. Verificar lista blanca (Whitelist) configurada por el usuario
        for whiteItem in whitelist {
            let trimmed = (whiteItem.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).expandingTildeInPath
            guard !trimmed.isEmpty else { continue }
            
            let excludedPath = canonicalPath(URL(fileURLWithPath: trimmed))
            let pathExcluded = trimmed.hasPrefix("/") &&
                (path == excludedPath || path.hasPrefix(excludedPath + "/") || excludedPath.hasPrefix(path + "/"))
            let nameExcluded = !trimmed.contains("/") && (canonicalURL.pathComponents.contains(trimmed) || url.standardizedFileURL.pathComponents.contains(trimmed))
            if pathExcluded || nameExcluded {
                return (false, "El elemento se encuentra en la lista blanca de exclusiones.")
            }
        }
        
        return (true, nil)
    }
}
