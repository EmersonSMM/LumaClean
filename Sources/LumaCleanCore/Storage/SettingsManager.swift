import Foundation

/// Modelo codificable de configuración de la aplicación LumaClean (Versión 2)
public struct LumaCleanSettings: Codable {
    public var dryRunMode: Bool
    public var useTrash: Bool // Por defecto: Papelera; conserva las preferencias guardadas.
    public var minLargeFileSizeMB: Int
    public var language: String
    public var whitelist: [String]
    
    // Salvaguardas y Confirmaciones
    public var confirmBeforeDelete: Bool
    public var confirmThresholdGB: Int
    
    // Ajustes de Tema y Experiencia
    public var theme: String
    public var isFirstLaunch: Bool
    public var dismissedBackgroundNotice: Bool
    
    // Ajustes de Proceso en Segundo Plano y Barra de Menú
    public var keepAliveInBackground: Bool
    public var startAtLogin: Bool
    public var startInBackground: Bool
    public var showMenuBarIcon: Bool
    public var showMenuBarMetric: String // "none", "ram", "cpu", "disk"
    public var showFreeSpaceInMenuBar: Bool
    
    // Alertas y Notificaciones del Sistema
    public var enableAlerts: Bool
    public var enableNotifications: Bool
    public var alertRamThreshold: Int
    public var alertTempThreshold: Int
    public var alertDiskThresholdGB: Int
    
    // Automatización, Filtros y Retención
    public var autoCleanSchedule: String // "never", "daily", "weekly", "monthly"
    public var defaultSmartScanCategories: [String]
    public var excludedVolumes: [String]
    public var historyRetentionDays: Int // 30, 90, 0 (siempre)
    
    public static var `default`: LumaCleanSettings {
        LumaCleanSettings(
            dryRunMode: false,
            useTrash: true,
            minLargeFileSizeMB: 50,
            language: "es",
            whitelist: [],
            confirmBeforeDelete: true,
            confirmThresholdGB: 5,
            theme: "dark",
            isFirstLaunch: true,
            dismissedBackgroundNotice: false,
            keepAliveInBackground: true,
            startAtLogin: false,
            startInBackground: true,
            showMenuBarIcon: true,
            showMenuBarMetric: "ram",
            showFreeSpaceInMenuBar: true,
            enableAlerts: true,
            enableNotifications: true,
            alertRamThreshold: 85,
            alertTempThreshold: 85,
            alertDiskThresholdGB: 10,
            autoCleanSchedule: "never",
            defaultSmartScanCategories: [
                "Cachés de Usuario",
                "Registros del Sistema",
                "Papelera",
                "Basura de Xcode",
                "Descargas de Correo",
                "Cachés de Navegadores"
            ],
            excludedVolumes: [],
            historyRetentionDays: 90
        )
    }
}

/// Gestor de persistencia de configuración local con guardado atómico
public final class SettingsManager {
    public static let shared = SettingsManager()
    
    private let fileManager = FileManager.default
    private let settingsURL: URL
    
    public private(set) var settings: LumaCleanSettings
    
    private init() {
        let appSupport = ProcessInfo.processInfo.environment["LUMACLEAN_DATA_DIRECTORY"]
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/LumaClean", isDirectory: true)
        
        try? fileManager.createDirectory(at: appSupport, withIntermediateDirectories: true)
        self.settingsURL = appSupport.appendingPathComponent("settings.json")
        
        if let data = try? Data(contentsOf: settingsURL),
           let loaded = try? JSONDecoder().decode(LumaCleanSettings.self, from: data) {
            self.settings = loaded
        } else {
            self.settings = .default
            save()
        }
    }
    
    public func update(
        dryRunMode: Bool? = nil,
        useTrash: Bool? = nil,
        minLargeFileSizeMB: Int? = nil,
        language: String? = nil,
        whitelist: [String]? = nil,
        confirmBeforeDelete: Bool? = nil,
        confirmThresholdGB: Int? = nil,
        theme: String? = nil,
        isFirstLaunch: Bool? = nil,
        dismissedBackgroundNotice: Bool? = nil,
        keepAliveInBackground: Bool? = nil,
        startAtLogin: Bool? = nil,
        startInBackground: Bool? = nil,
        showMenuBarIcon: Bool? = nil,
        showMenuBarMetric: String? = nil,
        showFreeSpaceInMenuBar: Bool? = nil,
        enableAlerts: Bool? = nil,
        enableNotifications: Bool? = nil,
        alertRamThreshold: Int? = nil,
        alertTempThreshold: Int? = nil,
        alertDiskThresholdGB: Int? = nil,
        autoCleanSchedule: String? = nil,
        defaultSmartScanCategories: [String]? = nil,
        excludedVolumes: [String]? = nil,
        historyRetentionDays: Int? = nil
    ) {
        if let dryRun = dryRunMode { settings.dryRunMode = dryRun }
        if let trash = useTrash { settings.useTrash = trash }
        if let size = minLargeFileSizeMB { settings.minLargeFileSizeMB = size }
        if let lang = language { settings.language = lang }
        if let list = whitelist { settings.whitelist = list }
        if let confirm = confirmBeforeDelete { settings.confirmBeforeDelete = confirm }
        if let thresh = confirmThresholdGB { settings.confirmThresholdGB = thresh }
        if let t = theme { settings.theme = t }
        if let first = isFirstLaunch { settings.isFirstLaunch = first }
        if let dismissed = dismissedBackgroundNotice { settings.dismissedBackgroundNotice = dismissed }
        if let keep = keepAliveInBackground { settings.keepAliveInBackground = keep }
        if let start = startAtLogin { settings.startAtLogin = start }
        if let bg = startInBackground { settings.startInBackground = bg }
        if let mIcon = showMenuBarIcon { settings.showMenuBarIcon = mIcon }
        if let metric = showMenuBarMetric { settings.showMenuBarMetric = metric }
        if let freeM = showFreeSpaceInMenuBar { settings.showFreeSpaceInMenuBar = freeM }
        if let alerts = enableAlerts { settings.enableAlerts = alerts }
        if let notifs = enableNotifications { settings.enableNotifications = notifs }
        if let ramTh = alertRamThreshold { settings.alertRamThreshold = ramTh }
        if let tempTh = alertTempThreshold { settings.alertTempThreshold = tempTh }
        if let diskTh = alertDiskThresholdGB { settings.alertDiskThresholdGB = diskTh }
        if let sched = autoCleanSchedule { settings.autoCleanSchedule = sched }
        if let cats = defaultSmartScanCategories { settings.defaultSmartScanCategories = cats }
        if let vols = excludedVolumes { settings.excludedVolumes = vols }
        if let ret = historyRetentionDays { settings.historyRetentionDays = ret }
        save()
    }
    
    public func addWhitelistItem(_ item: String) {
        let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !settings.whitelist.contains(trimmed) else { return }
        settings.whitelist.append(trimmed)
        save()
    }
    
    public func removeWhitelistItem(_ item: String) {
        settings.whitelist.removeAll { $0 == item }
        save()
    }
    
    public func resetToDefaults() {
        self.settings = .default
        save()
    }
    
    public func exportSettingsJSON() -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        if let data = try? encoder.encode(settings), let str = String(data: data, encoding: .utf8) {
            return str
        }
        return nil
    }
    
    public func importSettingsJSON(_ json: String) -> Bool {
        guard let data = json.data(using: .utf8),
              let loaded = try? JSONDecoder().decode(LumaCleanSettings.self, from: data) else {
            return false
        }
        self.settings = loaded
        save()
        return true
    }
    
    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }
}
