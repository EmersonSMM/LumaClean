import Foundation
import AppKit

/// Tipos de componentes residuales de una aplicación
public enum LumaAppFileType: String, CaseIterable, Identifiable, Codable {
    case binary = "Aplicación Principal (.app)"
    case applicationSupport = "Application Support"
    case caches = "Cachés"
    case preferences = "Preferencias (.plist)"
    case containers = "Contenedores Sandbox"
    case groupContainers = "Contenedores Compartidos"
    case savedState = "Estado Guardado"
    case logs = "Registros y Diagnósticos"
    case webKit = "Almacenamiento WebKit"
    case cookies = "Cookies de Aplicación"
    case launchAgents = "Servicios de Inicio (LaunchAgents)"
    case launchDaemons = "Demonios del Sistema (LaunchDaemons)"
    case privilegedHelpers = "Herramientas Privilegiadas"
    case other = "Otros Archivos Residuales"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .binary: return "app.badge"
        case .applicationSupport: return "folder.badge.gearshape"
        case .caches: return "bolt.horizontal.circle"
        case .preferences: return "switch.2"
        case .containers: return "shippingbox"
        case .groupContainers: return "person.2.badge.gearshape"
        case .savedState: return "clock.arrow.circlepath"
        case .logs: return "doc.text"
        case .webKit: return "safari"
        case .cookies: return "circle.hexagongrid.fill"
        case .launchAgents: return "rocket"
        case .launchDaemons: return "cpu"
        case .privilegedHelpers: return "lock.shield"
        case .other: return "doc"
        }
    }
}

/// Elemento de archivo individual perteneciente a una aplicación
public struct LumaAppFile: Identifiable, Hashable {
    public let id: UUID
    public let snapshot: FileSnapshot?
    public let url: URL
    public let name: String
    public let size: Int64
    public let type: LumaAppFileType
    public var isSelected: Bool
    /// Coincide solo por el nombre visible: podría pertenecer a otra app.
    public let matchedByName: Bool
    /// No se puede borrar sin administrador, así que no se ofrece marcarlo.
    public let requiresAdmin: Bool

    public init(url: URL, size: Int64, type: LumaAppFileType, isSelected: Bool = true, matchedByName: Bool = false) {
        self.id = UUID()
        self.snapshot = try? FileSnapshot.capture(url)
        self.url = url
        self.name = url.lastPathComponent
        self.size = size
        self.type = type
        self.matchedByName = matchedByName
        self.requiresAdmin = type == .launchDaemons || (FileManager.default.fileExists(atPath: url.path) &&
            !FileManager.default.isWritableFile(atPath: url.deletingLastPathComponent().path))
        self.isSelected = isSelected && !matchedByName && !requiresAdmin
    }

    public var isCacheData: Bool {
        !matchedByName && (type == .caches || type == .savedState || type == .webKit || type == .logs)
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

/// Representa una aplicación completa con sus residuos
public struct LumaAppInfo: Identifiable, Hashable {
    public let id: String // Bundle ID
    public let name: String
    public let bundleURL: URL
    public let version: String
    public var relatedFiles: [LumaAppFile]
    public var isSelected: Bool
    public var isProtectedSystemApp: Bool
    
    public static func == (lhs: LumaAppInfo, rhs: LumaAppInfo) -> Bool {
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
        relatedFiles: [LumaAppFile],
        isSelected: Bool = false,
        isProtectedSystemApp: Bool = false
    ) {
        self.id = bundleIdentifier
        self.name = name
        self.bundleURL = bundleURL
        self.version = version
        self.relatedFiles = relatedFiles
        self.isSelected = isSelected
        self.isProtectedSystemApp = isProtectedSystemApp
    }
    
    public var totalSize: Int64 {
        relatedFiles.reduce(0) { $0 + $1.size }
    }
    
    public var cacheOnlySize: Int64 {
        relatedFiles.filter { $0.isCacheData }.reduce(0) { $0 + $1.size }
    }

    public var selectedSize: Int64 {
        relatedFiles.filter { $0.isSelected }.reduce(0) { $0 + $1.size }
    }
    
    public var formattedTotalSize: String {
        ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
    }
    
    public var formattedCacheOnlySize: String {
        ByteCountFormatter.string(fromByteCount: cacheOnlySize, countStyle: .file)
    }
}

/// Coincidencia estricta por identificador de paquete.
public enum AppMatching {
    /// `entry` es el nombre de un archivo en Library. Admite el identificador exacto o seguido de un punto,
    /// salvo que pertenezca a otra app instalada con un identificador más específico.
    public static func belongs(_ entry: String, to bundleID: String, otherIDs: Set<String>) -> Bool {
        func matches(_ id: String) -> Bool {
            let entry = entry.lowercased(), id = id.lowercased()
            return entry == id || entry.hasPrefix(id + ".")
        }
        guard !bundleID.hasPrefix("unknown."), matches(bundleID) else { return false }
        return !otherIDs.contains { $0.count > bundleID.count && matches($0) }
    }

    /// Contenedores compartidos: `group.<id>` o `<equipo>.<id>`.
    public static func groupBelongs(_ entry: String, to bundleID: String) -> Bool {
        guard !bundleID.hasPrefix("unknown.") else { return false }
        let entry = entry.lowercased(), id = bundleID.lowercased()
        return entry == id || entry.hasSuffix("." + id)
    }
}

/// Motor de desinstalación completa y limpia de aplicaciones con purga de procesos y servicios
public final class UninstallerEngine {
    private let fileManager = FileManager.default
    public let diagnostics = ScanDiagnostics()
    private func contents(_ url: URL) -> [URL] {
        if SecurityGuard.excludedFromScan(url, settings: SettingsManager.shared.settings) { return [] }
        do { return try fileManager.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) }
        catch { diagnostics.record(url, error, optional: true); return [] }
    }
    private func size(_ url: URL) -> Int64 { FileInventory.size(url, diagnostics: diagnostics, optional: true) }
    
    private let serviceController: ServiceController
    private let scope: DeletionScope
    public init(serviceController: ServiceController = ServiceController(), scope: DeletionScope = .uninstaller()) {
        self.serviceController = serviceController; self.scope = scope
    }
    
    public func scanInstalledApps(
        progress: @escaping (String, Double) -> Void
    ) async -> [LumaAppInfo] {
        diagnostics.reset()
        var appDirectories: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true)
        ]
        
        let userApps = fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
        appDirectories.append(userApps)
        
        var appURLs: [URL] = []
        for dir in appDirectories {
            do {
                let contents = contents(dir)
                for item in contents where item.pathExtension == "app" {
                    appURLs.append(item)
                }
            }
        }
        
        let installedIDs = Set(appURLs.compactMap { Bundle(url: $0)?.bundleIdentifier })
        var apps: [LumaAppInfo] = []
        let total = Double(appURLs.count)
        
        for (index, appURL) in appURLs.enumerated() {
            if SecurityGuard.excludedFromScan(appURL, settings: SettingsManager.shared.settings) { continue }
            if Task.isCancelled { break }
            let frac = total > 0 ? Double(index) / total : 0
            progress("Analizando \(appURL.deletingPathExtension().lastPathComponent)...", frac)
            
            if let appInfo = analyzeApp(at: appURL, installedIDs: installedIDs) {
                apps.append(appInfo)
            }
        }
        
        progress("Análisis de aplicaciones finalizado", 1.0)
        return apps.sorted { $0.totalSize > $1.totalSize }
    }
    
    private func analyzeApp(at appURL: URL, installedIDs: Set<String>) -> LumaAppInfo? {
        guard let bundle = Bundle(url: appURL) else { return nil }
        
        let bundleID = bundle.bundleIdentifier ?? "unknown.\(appURL.deletingPathExtension().lastPathComponent)"
        let name = (bundle.infoDictionary?["CFBundleDisplayName"] as? String)
            ?? (bundle.infoDictionary?["CFBundleName"] as? String)
            ?? appURL.deletingPathExtension().lastPathComponent
        let version = (bundle.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0"
        
        let isProtected = SecurityGuard.isAppleSystemApp(url: appURL)
        
        var relatedFiles: [LumaAppFile] = []
        
        // 1. Binario principal (.app)
        let binarySize = size(appURL)
        relatedFiles.append(LumaAppFile(url: appURL, size: binarySize, type: .binary, isSelected: !isProtected))
        
        // 2. Escaneo de huérfanos y dependencias en Library
        let home = fileManager.homeDirectoryForCurrentUser
        let pathsToCheck: [(URL, LumaAppFileType)] = [
            (home.appendingPathComponent("Library/Application Support/\(name)"), .applicationSupport),
            (home.appendingPathComponent("Library/Application Support/\(bundleID)"), .applicationSupport),
            (URL(fileURLWithPath: "/Library/Application Support/\(name)"), .applicationSupport),
            (URL(fileURLWithPath: "/Library/Application Support/\(bundleID)"), .applicationSupport),
            (home.appendingPathComponent("Library/Caches/\(bundleID)"), .caches),
            (home.appendingPathComponent("Library/Caches/\(name)"), .caches),
            (URL(fileURLWithPath: "/Library/Caches/\(bundleID)"), .caches),
            (home.appendingPathComponent("Library/Preferences/\(bundleID).plist"), .preferences),
            (home.appendingPathComponent("Library/Containers/\(bundleID)"), .containers),
            (home.appendingPathComponent("Library/Saved Application State/\(bundleID).savedState"), .savedState),
            (home.appendingPathComponent("Library/HTTPStorages/\(bundleID)"), .other),
            (home.appendingPathComponent("Library/WebKit/\(bundleID)"), .webKit),
            (home.appendingPathComponent("Library/Cookies/\(bundleID).binarycookies"), .cookies),
            (home.appendingPathComponent("Library/Logs/\(name)"), .logs),
            (home.appendingPathComponent("Library/Logs/\(bundleID)"), .logs)
        ]
        
        let whitelist = SettingsManager.shared.settings.whitelist
        var seen = Set<String>()
        for (path, type) in pathsToCheck {
            guard SecurityGuard.validate(url: path, whitelist: whitelist).isSafe,
                  seen.insert(path.path.lowercased()).inserted else { continue }
            let entry = path.lastPathComponent
            let byName = entry.lowercased() == name.lowercased() && entry.lowercased() != bundleID.lowercased()
            let size = size(path)
            if size > 0 {
                relatedFiles.append(LumaAppFile(url: path, size: size, type: type, isSelected: !isProtected, matchedByName: byName))
            }
        }

        // Servicios y helpers: solo por identificador, nunca por fragmentos del nombre.
        let serviceDirs: [(URL, LumaAppFileType)] = [
            (home.appendingPathComponent("Library/LaunchAgents"), .launchAgents),
            (URL(fileURLWithPath: "/Library/LaunchAgents"), .launchAgents),
            (URL(fileURLWithPath: "/Library/LaunchDaemons"), .launchDaemons),
            (URL(fileURLWithPath: "/Library/PrivilegedHelperTools"), .privilegedHelpers)
        ]
        let otherIDs = installedIDs.subtracting([bundleID])
        for (directory, type) in serviceDirs {
            for file in contents(directory) where AppMatching.belongs(file.lastPathComponent, to: bundleID, otherIDs: otherIDs) {
                relatedFiles.append(LumaAppFile(url: file, size: max(512, size(file)), type: type,
                                                isSelected: !isProtected && type == .launchAgents))
            }
        }

        // Los contenedores compartidos pueden servir a otras apps: se ofrecen sin marcar.
        for group in contents(home.appendingPathComponent("Library/Group Containers", isDirectory: true))
        where AppMatching.groupBelongs(group.lastPathComponent, to: bundleID) {
            guard SecurityGuard.validate(url: group, whitelist: whitelist).isSafe else { continue }
            let size = size(group)
            if size > 0 {
                relatedFiles.append(LumaAppFile(url: group, size: size, type: .groupContainers, isSelected: false))
            }
        }

        return LumaAppInfo(
            bundleIdentifier: bundleID,
            name: name,
            bundleURL: appURL,
            version: version,
            relatedFiles: relatedFiles,
            isProtectedSystemApp: isProtected
        )
    }
    
    /// Solo pide cierre normal a la copia exacta de la app; nunca mata por coincidencia de nombre.
    public func terminateAppProcesses(app: LumaAppInfo) -> (terminatedCount: Int, failedPIDs: [Int32]) {
        guard !SettingsManager.shared.settings.dryRunMode else { return (0, []) }
        var terminated = 0
        var failed: [Int32] = []
        for running in NSWorkspace.shared.runningApplications {
            guard running.processIdentifier != ProcessInfo.processInfo.processIdentifier,
                  running.bundleURL?.resolvingSymlinksInPath() == app.bundleURL.resolvingSymlinksInPath() else { continue }
            _ = running.terminate()
            // Si hay un diálogo de guardar, conservar archivos y pedir reintentar.
            usleep(200_000)
            if running.isTerminated { terminated += 1 } else { failed.append(running.processIdentifier) }
        }
        return (terminated, failed)
    }

    /// Solo descarga servicios seleccionados y detiene la desinstalación ante cualquier fallo.
    public func unloadServices(for app: LumaAppInfo) -> [String] {
        let settings = SettingsManager.shared.settings
        if settings.dryRunMode { return [] }
        var errors: [String] = []
        for file in app.relatedFiles where file.isSelected && (file.type == .launchAgents || file.type == .launchDaemons) {
            do {
                let data = try Data(contentsOf: file.url)
                guard let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any], let label = plist["Label"] as? String else { throw FileOperationError.rejected("Plist de servicio inválido") }
                let item = LumaStartupItem(label: label, name: file.name, plistURL: file.url, itemType: file.type == .launchDaemons ? .systemDaemon : .userAgent, executablePath: nil)
                try serviceController.unload(item, settings: settings)
            } catch { errors.append("\(file.url.path): \(error.localizedDescription)") }
        }
        return errors
    }

    /// Desinstalación limpia, completa y verificada de la aplicación
    public func uninstall(app: LumaAppInfo) async -> (cleanedBytes: Int64, errors: [String], processesTerminated: Int) {
        guard !app.isProtectedSystemApp else {
            return (0, ["No se permite desinstalar aplicaciones protegidas del sistema Apple."], 0)
        }
        
        let settings = SettingsManager.shared.settings
        let selectedFiles = app.relatedFiles.filter { $0.isSelected }
        guard !selectedFiles.isEmpty else { return (0, ["No hay elementos marcados."], 0) }
do {
            for file in selectedFiles {
                try FileOperations.validateTree(file.url, settings: settings, scope: scope)
                guard let snapshot = file.snapshot, try FileSnapshot.capture(file.url) == snapshot else { throw FileOperationError.rejected("El archivo cambió: \(file.url.path). Vuelve a escanear.") }
                if !settings.dryRunMode && !fileManager.isWritableFile(atPath: file.url.deletingLastPathComponent().path) { throw FileOperationError.rejected("Requiere permisos de administrador: \(file.url.path)") }
                if file.type == .launchDaemons { throw FileOperationError.rejected("Un LaunchDaemon requiere administrador; no hay helper privilegiado instalado.") }
            }
        } catch { return (0, [error.localizedDescription], 0) }
        if settings.dryRunMode {
            let result = await deleteFiles(selectedFiles, appName: app.name)
            return (result.cleanedBytes, result.errors, 0)
        }
        // 1. Detener todos los procesos y demonios activos
        let (procCount, failedPIDs) = terminateAppProcesses(app: app)
        var errors: [String] = []
        if !failedPIDs.isEmpty {
            errors.append("Cierra la aplicación y guarda los cambios antes de reintentar. Procesos activos: \(failedPIDs).")
            return (0, errors, procCount)
        }
        
        // 2. Descargar servicios de launchctl
        let serviceErrors = unloadServices(for: app)
        if !serviceErrors.isEmpty { return (0, serviceErrors, procCount) }
        
        // 3. Eliminar archivos y residuos con purga permanente
        let (freedBytes, deleteErrors) = await deleteFiles(selectedFiles, appName: app.name)
        errors.append(contentsOf: deleteErrors)
        
        // 4. Verificación final: comprobar que no queda ningún archivo ni proceso
        var remainingErrors: [String] = []
        for file in selectedFiles {
            if fileManager.fileExists(atPath: file.url.path) {
                remainingErrors.append("Residuo persistente: \(file.name) (requiere permisos de root o SIP)")
            }
        }
        errors.append(contentsOf: remainingErrors)
        
        SystemMetrics.shared.invalidateTrashCache()
        
        return (freedBytes, errors, procCount)
    }
    
    /// Limpia exclusivamente la caché y archivos temporales de la app sin desinstalarla
    public func cleanAppCacheOnly(app: LumaAppInfo) async -> (cleanedBytes: Int64, errors: [String]) {
        let cacheFiles = app.relatedFiles.filter { $0.isCacheData }
        let (freed, errs) = await deleteFiles(cacheFiles, appName: "\(app.name) (Caché)")
        return (freed, errs)
    }
    
    private func deleteFiles(_ files: [LumaAppFile], appName: String) async -> (cleanedBytes: Int64, errors: [String]) {
        let targets = files.map { FileOperationTarget(url: $0.url, size: $0.size, snapshot: $0.snapshot) }
        return FileOperations.run(targets, module: "Desinstalador", settings: SettingsManager.shared.settings, scope: scope)
    }
}
