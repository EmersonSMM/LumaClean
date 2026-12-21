import Foundation
import AppKit

public enum LumaStartupType: String, CaseIterable, Identifiable, Codable {
    case loginItem = "Elemento de Inicio (Login Item)"
    case userAgent = "LaunchAgent de Usuario"
    case systemAgent = "LaunchAgent del Sistema"
    case systemDaemon = "LaunchDaemon del Sistema"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .loginItem: return "person.crop.circle.badge.checkmark"
        case .userAgent: return "person.crop.circle.badge.clock"
        case .systemAgent: return "gearshape.arrow.triangle.2.circlepath"
        case .systemDaemon: return "cpu"
        }
    }
}

public struct LumaStartupItem: Identifiable, Hashable {
    public let id: String // Label o Nombre único
    public let name: String
    public let snapshot: FileSnapshot?
    public let plistURL: URL
    public let itemType: LumaStartupType
    public let executablePath: String?
    public let developer: String
    public let isProtected: Bool
    public let requiresAdmin: Bool
    public var isEnabled: Bool
    public let isStateKnown: Bool
    
    public init(
        label: String,
        name: String,
        plistURL: URL,
        itemType: LumaStartupType,
        executablePath: String?,
        developer: String = "Desconocido",
        isProtected: Bool = false,
        requiresAdmin: Bool = false,
        isEnabled: Bool = true,
        isStateKnown: Bool = true
    ) {
        self.id = label
        self.name = name
        self.snapshot = try? FileSnapshot.capture(plistURL)
        self.plistURL = plistURL
        self.itemType = itemType
        self.executablePath = executablePath
        self.developer = developer
        self.isProtected = isProtected
        self.requiresAdmin = requiresAdmin
        self.isEnabled = isEnabled
        self.isStateKnown = isStateKnown
    }
}

public final class StartupEngine {
    private let fileManager = FileManager.default
    private let controller: ServiceController
    public let diagnostics = ScanDiagnostics()
    private var disabledStates: [String: [String: Bool]] = [:]
    private var readableDomains = Set<String>()
    
    public init(controller: ServiceController = ServiceController()) { self.controller = controller }
    
    public func listStartupItems() -> [LumaStartupItem] {
        diagnostics.reset()
        disabledStates = [:]; readableDomains = []
        for domain in [ServiceController.domain(.userAgent), "system"] {
            do { disabledStates[domain] = try controller.overrides(domain: domain); readableDomains.insert(domain) }
            catch { diagnostics.record(URL(fileURLWithPath: "/bin/launchctl"), error) }
        }
        var items: [LumaStartupItem] = []
        let home = fileManager.homeDirectoryForCurrentUser
        
        // 1. LaunchAgents y LaunchDaemons
        let searchPaths: [(URL, LumaStartupType)] = [
            (home.appendingPathComponent("Library/LaunchAgents"), .userAgent),
            (URL(fileURLWithPath: "/Library/LaunchAgents"), .systemAgent),
            (URL(fileURLWithPath: "/Library/LaunchDaemons"), .systemDaemon)
        ]
        
        for (dirURL, type) in searchPaths {
            do {
                let files = try fileManager.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
                for file in files where file.pathExtension == "plist" {
                    if let item = parsePlist(at: file, type: type) {
                        items.append(item)
                    }
                }
            } catch { diagnostics.record(dirURL, error, optional: true) }
        }
        // 2. Elementos de Inicio registrados en la sesión (Login Items)
        let loginItems = listLoginItems()
        items.append(contentsOf: loginItems)
        
        return items.sorted {
            if $0.isProtected != $1.isProtected {
                return !$0.isProtected // No protegidos primero
            }
            return $0.name.lowercased() < $1.name.lowercased()
        }
    }
    
    private func parsePlist(at url: URL, type: LumaStartupType) -> LumaStartupItem? {
        guard let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        
        let label = (plist["Label"] as? String) ?? url.deletingPathExtension().lastPathComponent
        let name = url.deletingPathExtension().lastPathComponent
        
        var execPath: String? = nil
        if let program = plist["Program"] as? String {
            execPath = program
        } else if let args = plist["ProgramArguments"] as? [String], let first = args.first {
            execPath = first
        }
        
        let isApple = label.hasPrefix("com.apple.") || (execPath?.hasPrefix("/System/") == true)
        let requiresRoot = url.path.hasPrefix("/Library/")
        
        var developer = "Terceros"
        if isApple {
            developer = "Apple Inc. (Sistema)"
        } else if label.hasPrefix("com.google.") {
            developer = "Google LLC"
        } else if label.hasPrefix("com.microsoft.") {
            developer = "Microsoft Corporation"
        } else if label.hasPrefix("com.adobe.") {
            developer = "Adobe Inc."
        } else if label.hasPrefix("com.valvesoftware.") {
            developer = "Valve Corporation"
        } else {
            let parts = label.split(separator: ".")
            if parts.count >= 2 {
                developer = String(parts[1]).capitalized
            }
        }
        
        let disabled = (plist["Disabled"] as? Bool) ?? false
        let domain = ServiceController.domain(type)
        let isEnabled = !(disabledStates[domain]?[label] ?? disabled)
        
        return LumaStartupItem(
            label: label,
            name: name,
            plistURL: url,
            itemType: type,
            executablePath: execPath,
            developer: developer,
            isProtected: isApple,
            requiresAdmin: requiresRoot,
            isEnabled: isEnabled,
            isStateKnown: readableDomains.contains(domain)
        )
    }
    
    private func listLoginItems() -> [LumaStartupItem] {
        // Consultar ítems de arranque conocidos del usuario
        var items: [LumaStartupItem] = []
        
        // Verificar si la app propia está en Login Items
        let ownBundleID = Bundle.main.bundleIdentifier ?? "com.antigravity.LumaClean"
        let isOwnEnabled = LoginItemService.shared.isEnabledInSystem
        
        items.append(LumaStartupItem(
            label: ownBundleID,
            name: "LumaClean Monitor",
            plistURL: Bundle.main.bundleURL,
            itemType: .loginItem,
            executablePath: Bundle.main.bundlePath,
            developer: "Antigravity",
            isProtected: false,
            requiresAdmin: false,
            isEnabled: isOwnEnabled
        ))
        
        return items
    }
    
    /// Activa o desactiva de forma reversible un elemento de inicio
    public func toggleItem(_ item: LumaStartupItem, enable: Bool) -> (success: Bool, message: String) {
        guard !item.isProtected else {
            return (false, "Elemento protegido por Apple macOS (solo lectura).")
        }
        
        if SettingsManager.shared.settings.dryRunMode {
            return (true, "Simulación: no se modificó el elemento de inicio.")
        }

        if item.itemType == .loginItem {
            let ownID = Bundle.main.bundleIdentifier ?? "com.antigravity.LumaClean"
            if item.id == ownID {
                let res = enable ? LoginItemService.shared.enable() : LoginItemService.shared.disable()
                return (res.success, res.message)
            }
            return (false, "Gestiona este elemento desde Ajustes del Sistema > General > Ítems de inicio.")
        }
        
        if item.itemType == .systemDaemon {
            return AdministratorService().perform(item, action: enable ? .enable : .disable, settings: SettingsManager.shared.settings)
        }
        return controller.setEnabled(item, enabled: enable, settings: SettingsManager.shared.settings)
    }

    /// Elimina según la política común, sin descargar servicios en modo simulación.
    public func deleteItem(_ item: LumaStartupItem) -> (success: Bool, message: String) {
        guard !item.isProtected, item.itemType != .loginItem else { return (false, "Elemento protegido o administrado por macOS") }
        let settings = SettingsManager.shared.settings
        do {
            try controller.validate(item, settings: settings)
            guard DeletionScope.startup().allows(item.plistURL) else { throw FileOperationError.rejected("Solo se eliminan LaunchAgents") }
            if !settings.dryRunMode {
                guard fileManager.isWritableFile(atPath: item.plistURL.deletingLastPathComponent().path) else { throw FileOperationError.rejected("No hay permisos de escritura para retirar el plist; requiere administrador") }
            }
            try controller.unload(item, settings: settings)
        } catch { return (false, error.localizedDescription) }
        let result = FileOperations.run([FileOperationTarget(url: item.plistURL, size: item.snapshot?.size ?? 0, snapshot: item.snapshot)], module: "Inicio", settings: SettingsManager.shared.settings, scope: .startup())
        return (result.errors.isEmpty, result.errors.isEmpty ? "Elemento procesado; servicio descargado (sin cambios en simulación)." : result.errors.joined(separator: "\n"))
    }
}
