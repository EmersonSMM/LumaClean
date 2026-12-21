import Foundation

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
}

public struct LumaPrivacyItem: Identifiable, Hashable {
    public let id: UUID
    public let browser: LumaBrowserType
    public let title: String
    public let snapshot: FileSnapshot?
    public let url: URL
    public let size: Int64
    public var isSelected: Bool
    
    public init(browser: LumaBrowserType, title: String, url: URL, size: Int64, isSelected: Bool = true) {
        self.id = UUID()
        self.browser = browser
        self.title = title
        self.snapshot = try? FileSnapshot.capture(url)
        self.url = url
        self.size = size
        self.isSelected = isSelected
    }
    
    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

public final class PrivacyEngine {
    private let fileManager = FileManager.default
    public let diagnostics = ScanDiagnostics()
    
    public init() {}
    
    public func scanPrivacyTraces() -> [LumaPrivacyItem] {
        diagnostics.reset()
        var items: [LumaPrivacyItem] = []
        let home = fileManager.homeDirectoryForCurrentUser
        
        let definitions: [(LumaBrowserType, String, URL)] = [
            (.safari, "Cookies de Safari", home.appendingPathComponent("Library/Containers/com.apple.Safari/Data/Library/Cookies/Cookies.binarycookies")),
            (.safari, "Historial de Safari", home.appendingPathComponent("Library/Containers/com.apple.Safari/Data/Library/Safari/History.db")),
            (.chrome, "Cookies de Chrome", home.appendingPathComponent("Library/Application Support/Google/Chrome/Default/Cookies")),
            (.chrome, "Historial de Chrome", home.appendingPathComponent("Library/Application Support/Google/Chrome/Default/History")),
            (.brave, "Cookies de Brave", home.appendingPathComponent("Library/Application Support/BraveSoftware/Brave-Browser/Default/Cookies")),
            (.brave, "Historial de Brave", home.appendingPathComponent("Library/Application Support/BraveSoftware/Brave-Browser/Default/History")),
            (.edge, "Cookies de Edge", home.appendingPathComponent("Library/Application Support/Microsoft Edge/Default/Cookies")),
            (.edge, "Historial de Edge", home.appendingPathComponent("Library/Application Support/Microsoft Edge/Default/History"))
        ]
        
        for (browser, title, fileURL) in definitions {
            if SecurityGuard.excludedFromScan(fileURL, settings: SettingsManager.shared.settings) { continue }
            do {
                let attrs = try fileManager.attributesOfItem(atPath: fileURL.path)
                let size = (attrs[.size] as? Int64) ?? 0
                if size > 0 {
                    items.append(LumaPrivacyItem(browser: browser, title: title, url: fileURL, size: size))
                }
            } catch { diagnostics.record(fileURL, error, optional: true) }
        }
        return items
    }
    
    public func clean(items: [LumaPrivacyItem]) async -> (cleanedBytes: Int64, errors: [String]) {
        let targets = items.filter { $0.isSelected }.map { FileOperationTarget(url: $0.url, size: $0.size, snapshot: $0.snapshot) }
        return FileOperations.run(targets, module: "Privacidad", settings: SettingsManager.shared.settings)
    }
}
