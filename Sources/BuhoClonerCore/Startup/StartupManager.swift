import Foundation

/// Tipo de elemento de inicio en macOS
public enum StartupItemType: String, CaseIterable, Identifiable {
    case userAgent = "LaunchAgent de Usuario"
    case systemAgent = "LaunchAgent del Sistema"
    case systemDaemon = "LaunchDaemon del Sistema"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .userAgent: return "person.crop.circle.badge.clock"
        case .systemAgent: return "gearshape.arrow.triangle.2.circlepath"
        case .systemDaemon: return "cpu"
        }
    }
}

/// Representa un elemento de inicio de sesión o servicio en segundo plano
public struct StartupItem: Identifiable, Hashable {
    public let id: String // Label
    public let name: String
    public let plistURL: URL
    public let itemType: StartupItemType
    public let executablePath: String?
    public var isEnabled: Bool
    
    public init(
        label: String,
        name: String,
        plistURL: URL,
        itemType: StartupItemType,
        executablePath: String?,
        isEnabled: Bool
    ) {
        self.id = label
        self.name = name
        self.plistURL = plistURL
        self.itemType = itemType
        self.executablePath = executablePath
        self.isEnabled = isEnabled
    }
}

/// Gestor de elementos de inicio y servicios de fondo en macOS
public final class StartupManager {
    private let fileManager = FileManager.default
    
    public init() {}
    
    /// Lista todos los elementos de inicio configurados en el sistema
    public func listStartupItems() -> [StartupItem] {
        var items: [StartupItem] = []
        
        let home = fileManager.homeDirectoryForCurrentUser
        let searchPaths: [(URL, StartupItemType)] = [
            (home.appendingPathComponent("Library/LaunchAgents"), .userAgent),
            (URL(fileURLWithPath: "/Library/LaunchAgents"), .systemAgent),
            (URL(fileURLWithPath: "/Library/LaunchDaemons"), .systemDaemon)
        ]
        
        for (dirURL, type) in searchPaths {
            guard fileManager.fileExists(atPath: dirURL.path) else { continue }
            
            if let files = try? fileManager.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                for file in files where file.pathExtension == "plist" {
                    if let item = parsePlist(at: file, type: type) {
                        items.append(item)
                    }
                }
            }
        }
        
        return items.sorted { $0.name.lowercased() < $1.name.lowercased() }
    }
    
    private func parsePlist(at url: URL, type: StartupItemType) -> StartupItem? {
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
        
        let runAtLoad = (plist["RunAtLoad"] as? Bool) ?? true
        let disabled = (plist["Disabled"] as? Bool) ?? false
        let isEnabled = runAtLoad && !disabled
        
        return StartupItem(
            label: label,
            name: name,
            plistURL: url,
            itemType: type,
            executablePath: execPath,
            isEnabled: isEnabled
        )
    }
    
    /// Habilita o deshabilita un elemento de inicio mediante launchctl
    public func toggleItem(_ item: StartupItem, enable: Bool) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        
        if enable {
            process.arguments = ["load", "-w", item.plistURL.path]
        } else {
            process.arguments = ["unload", "-w", item.plistURL.path]
        }
        
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }
    
    /// Elimina el archivo plist del elemento de inicio
    public func deleteItem(_ item: StartupItem) -> Bool {
        _ = toggleItem(item, enable: false)
        do {
            try fileManager.removeItem(at: item.plistURL)
            return true
        } catch {
            return false
        }
    }
}
