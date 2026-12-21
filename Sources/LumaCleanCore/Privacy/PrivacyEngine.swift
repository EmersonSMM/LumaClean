import Foundation
import AppKit

public enum LumaBrowserType: String, CaseIterable, Identifiable, Codable {
    case safari = "Safari"
    case chrome = "Google Chrome"
    case brave = "Brave Browser"
    case firefox = "Mozilla Firefox"
    case edge = "Microsoft Edge"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .safari: return "safari"
        case .chrome, .brave, .firefox, .edge: return "globe"
        }
    }

    public var bundleIdentifier: String {
        switch self {
        case .safari: return "com.apple.Safari"
        case .chrome: return "com.google.Chrome"
        case .brave: return "com.brave.Browser"
        case .firefox: return "org.mozilla.firefox"
        case .edge: return "com.microsoft.edgemac"
        }
    }
}

public struct LumaPrivacyItem: Identifiable, Hashable {
    public let id: UUID
    public let browser: LumaBrowserType
    public let title: String
    public let snapshot: FileSnapshot?
    public let url: URL
    public let size: Int64
    public var isSelected: Bool
    
    /// Archivos auxiliares de SQLite (-wal, -shm, -journal): se borran junto con la base.
    public let companions: [URL]
    let companionSnapshots: [FileSnapshot?]

    public init(browser: LumaBrowserType, title: String, url: URL, size: Int64, isSelected: Bool = true, companions: [URL] = []) {
        self.id = UUID()
        self.browser = browser
        self.title = title
        self.snapshot = try? FileSnapshot.capture(url)
        self.url = url
        self.size = size
        self.isSelected = isSelected
        self.companions = companions
        self.companionSnapshots = companions.map { try? FileSnapshot.capture($0) }
    }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

private struct PrivacyDefinition {
    let browser: LumaBrowserType
    let title: String
    let url: URL
    /// Las cookies cierran sesiones: nunca vienen marcadas.
    let preselected: Bool
}

public final class PrivacyEngine {
    private let fileManager = FileManager.default
    public let diagnostics = ScanDiagnostics()

    private let home: URL
    private let customScope: DeletionScope?
    private let isRunning: (LumaBrowserType) -> Bool

    public init(scope: DeletionScope? = nil, home: URL = DeletionScope.realHome,
                isRunning: ((LumaBrowserType) -> Bool)? = nil) {
        self.customScope = scope
        self.home = home
        self.isRunning = isRunning ?? { !NSRunningApplication.runningApplications(withBundleIdentifier: $0.bundleIdentifier).isEmpty }
    }

    private func profiles(_ base: String, matching: (String) -> Bool) -> [URL] {
        let folder = home.appendingPathComponent(base, isDirectory: true)
        do {
            return try fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])
                .filter { matching($0.lastPathComponent) && (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch { diagnostics.record(folder, error, optional: true); return [] }
    }

    private func definitions() -> [PrivacyDefinition] {
        var result: [PrivacyDefinition] = []
        func add(_ browser: LumaBrowserType, _ title: String, _ url: URL, _ preselected: Bool) {
            result.append(PrivacyDefinition(browser: browser, title: title, url: url, preselected: preselected))
        }
        add(.safari, "Cookies de Safari", home.appendingPathComponent("Library/Containers/com.apple.Safari/Data/Library/Cookies/Cookies.binarycookies"), false)
        add(.safari, "Historial de Safari", home.appendingPathComponent("Library/Safari/History.db"), true)

        let chromium: [(LumaBrowserType, String, String)] = [
            (.chrome, "Chrome", "Library/Application Support/Google/Chrome"),
            (.brave, "Brave", "Library/Application Support/BraveSoftware/Brave-Browser"),
            (.edge, "Edge", "Library/Application Support/Microsoft Edge")
        ]
        for (browser, name, base) in chromium {
            for profile in profiles(base, matching: { $0 == "Default" || $0.hasPrefix("Profile ") }) {
                let label = profile.lastPathComponent == "Default" ? name : "\(name) (\(profile.lastPathComponent))"
                add(browser, "Cookies de \(label)", profile.appendingPathComponent("Cookies"), false)
                add(browser, "Cookies de \(label)", profile.appendingPathComponent("Network/Cookies"), false)
                add(browser, "Historial de \(label)", profile.appendingPathComponent("History"), true)
            }
        }
        // Firefox guarda el historial junto a los marcadores (places.sqlite): solo se ofrecen las cookies.
        for profile in profiles("Library/Application Support/Firefox/Profiles", matching: { _ in true }) {
            add(.firefox, "Cookies de Firefox (\(profile.lastPathComponent))", profile.appendingPathComponent("cookies.sqlite"), false)
        }
        return result
    }

    private static func companions(of url: URL) -> [URL] {
        ["-wal", "-shm", "-journal"].map { URL(fileURLWithPath: url.path + $0) }
    }

    public func scanPrivacyTraces() -> [LumaPrivacyItem] {
        diagnostics.reset()
        var items: [LumaPrivacyItem] = []
        for definition in definitions() {
            let fileURL = definition.url
            if SecurityGuard.excludedFromScan(fileURL, settings: SettingsManager.shared.settings) { continue }
            do {
                let size = (try fileManager.attributesOfItem(atPath: fileURL.path)[.size] as? Int64) ?? 0
                let extras = Self.companions(of: fileURL).filter { fileManager.fileExists(atPath: $0.path) }
                let extraSize = extras.reduce(Int64(0)) { $0 + (((try? fileManager.attributesOfItem(atPath: $1.path))?[.size] as? Int64) ?? 0) }
                if size > 0 {
                    items.append(LumaPrivacyItem(browser: definition.browser, title: definition.title, url: fileURL,
                                                 size: size + extraSize, isSelected: definition.preselected, companions: extras))
                }
            } catch { diagnostics.record(fileURL, error, optional: true) }
        }
        return items
    }

    /// Borrado permanente: mandar rastros a la Papelera los dejaría recuperables.
    public func clean(items: [LumaPrivacyItem]) async -> (cleanedBytes: Int64, errors: [String]) {
        var targets: [FileOperationTarget] = []
        var errors: [String] = []
        var open = Set<LumaBrowserType>()
        for item in items where item.isSelected {
            if isRunning(item.browser) {
                if open.insert(item.browser).inserted { errors.append("Cierra \(item.browser.rawValue) por completo y vuelve a escanear.") }
                continue
            }
            // La base y sus auxiliares se borran juntos o no se borra ninguno.
            let files = [(item.url, item.snapshot)] + Array(zip(item.companions, item.companionSnapshots))
            guard files.allSatisfy({ url, snapshot in snapshot != nil && (try? FileSnapshot.capture(url)) == snapshot }) else {
                errors.append("\(item.title) cambió desde el escaneo. Vuelve a escanear.")
                continue
            }
            let companionBytes = item.companions.map { (((try? fileManager.attributesOfItem(atPath: $0.path))?[.size] as? Int64) ?? 0) }
            targets.append(FileOperationTarget(url: item.url, size: item.size - companionBytes.reduce(0, +), snapshot: item.snapshot))
            for (index, url) in item.companions.enumerated() {
                targets.append(FileOperationTarget(url: url, size: companionBytes[index], snapshot: item.companionSnapshots[index]))
            }
        }
        guard !targets.isEmpty else { return (0, errors) }
        let scope = customScope ?? .exactly(definitions().flatMap { [$0.url] + Self.companions(of: $0.url) })
        let result = FileOperations.run(targets, module: "Privacidad", settings: SettingsManager.shared.settings,
                                        scope: scope, permanently: true)
        return (result.cleanedBytes, errors + result.errors)
    }
}
