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

extension LumaCleanSettings {
    /// Una clave ausente toma su valor por defecto, para que añadir ajustes no borre los existentes.
    /// Un tipo incorrecto sí es un error: el archivo se respalda antes de sustituirlo.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        var s = Self.default
        func read<T: Decodable>(_ key: CodingKeys, into value: inout T) throws {
            if let stored = try c.decodeIfPresent(T.self, forKey: key) { value = stored }
        }
        try read(.dryRunMode, into: &s.dryRunMode)
        try read(.useTrash, into: &s.useTrash)
        try read(.minLargeFileSizeMB, into: &s.minLargeFileSizeMB)
        try read(.language, into: &s.language)
        try read(.whitelist, into: &s.whitelist)
        try read(.confirmBeforeDelete, into: &s.confirmBeforeDelete)
        try read(.confirmThresholdGB, into: &s.confirmThresholdGB)
        try read(.theme, into: &s.theme)
        try read(.isFirstLaunch, into: &s.isFirstLaunch)
        try read(.dismissedBackgroundNotice, into: &s.dismissedBackgroundNotice)
        try read(.keepAliveInBackground, into: &s.keepAliveInBackground)
        try read(.startAtLogin, into: &s.startAtLogin)
        try read(.startInBackground, into: &s.startInBackground)
        try read(.showMenuBarIcon, into: &s.showMenuBarIcon)
        try read(.showMenuBarMetric, into: &s.showMenuBarMetric)
        try read(.showFreeSpaceInMenuBar, into: &s.showFreeSpaceInMenuBar)
        try read(.enableAlerts, into: &s.enableAlerts)
        try read(.enableNotifications, into: &s.enableNotifications)
        try read(.alertRamThreshold, into: &s.alertRamThreshold)
        try read(.alertTempThreshold, into: &s.alertTempThreshold)
        try read(.alertDiskThresholdGB, into: &s.alertDiskThresholdGB)
        try read(.autoCleanSchedule, into: &s.autoCleanSchedule)
        try read(.defaultSmartScanCategories, into: &s.defaultSmartScanCategories)
        try read(.excludedVolumes, into: &s.excludedVolumes)
        try read(.historyRetentionDays, into: &s.historyRetentionDays)
        self = s
    }
}

/// Resultado de leer el archivo de ajustes.
public struct SettingsLoadResult {
    public let settings: LumaCleanSettings
    /// Falso si no se pudo respaldar un archivo ilegible: no se debe sobrescribir.
    public let canPersist: Bool
    public let recoveryNotice: String?

    public static func read(from url: URL) -> SettingsLoadResult {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return SettingsLoadResult(settings: .default, canPersist: true, recoveryNotice: nil)
        }
        if let data = try? Data(contentsOf: url), let loaded = try? JSONDecoder().decode(LumaCleanSettings.self, from: data) {
            return SettingsLoadResult(settings: loaded, canPersist: true, recoveryNotice: nil)
        }
        let backup = url.deletingLastPathComponent()
            .appendingPathComponent("settings.danado-\(Int(Date().timeIntervalSince1970))-\(UUID().uuidString.prefix(4)).json")
        let saved = (try? FileManager.default.copyItem(at: url, to: backup)) != nil
        // Sin la lista blanca del usuario, lo seguro es no borrar nada hasta que la revise.
        var safe = LumaCleanSettings.default
        safe.dryRunMode = true
        let notice = "No se pudieron leer tus ajustes. Se activó el modo simulación; revisa la lista blanca antes de desactivarlo. " +
            (saved ? "Copia del archivo anterior: \(backup.path)" : "El archivo original no se modificará: \(url.path)")
        return SettingsLoadResult(settings: safe, canPersist: saved, recoveryNotice: notice)
    }
}

/// Gestor de persistencia de configuración local con guardado atómico
public final class SettingsManager {
    public static let shared = SettingsManager()
    
    private let fileManager = FileManager.default
    private let settingsURL: URL
    
    /// Se lee y escribe desde varios hilos.
    private let lock = NSRecursiveLock()
    private var stored: LumaCleanSettings = .default
    public private(set) var settings: LumaCleanSettings {
        get { lock.lock(); defer { lock.unlock() }; return stored }
        set { lock.lock(); defer { lock.unlock() }; stored = newValue }
    }
public private(set) var recoveryNotice: String?
    private var canPersist = true

    private init() {
        let appSupport = ProcessInfo.processInfo.environment["LUMACLEAN_DATA_DIRECTORY"]
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? fileManager.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/LumaClean", isDirectory: true)
        
        try? fileManager.createDirectory(at: appSupport, withIntermediateDirectories: true)
        self.settingsURL = appSupport.appendingPathComponent("settings.json")
        
        let result = SettingsLoadResult.read(from: settingsURL)
        self.settings = result.settings
        self.canPersist = result.canPersist
        self.recoveryNotice = result.recoveryNotice
        if result.recoveryNotice != nil || !fileManager.fileExists(atPath: settingsURL.path) { save() }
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
        lock.lock(); defer { lock.unlock() }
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
        lock.lock(); defer { lock.unlock() }
let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !settings.whitelist.contains(trimmed) else { return }
        settings.whitelist.append(trimmed)
        save()
    }
    
    public func removeWhitelistItem(_ item: String) {
        lock.lock(); defer { lock.unlock() }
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
        // Un JSON ajeno no debe restablecer los ajustes ni vaciar la lista blanca.
        guard let data = json.data(using: .utf8),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              ["dryRunMode", "useTrash", "whitelist"].allSatisfy({ object[$0] != nil }),
              let loaded = try? JSONDecoder().decode(LumaCleanSettings.self, from: data) else {
            return false
        }
        self.settings = loaded
        save()
        return true
    }
    
    private func save() {
        guard canPersist else { return }
        if let data = try? JSONEncoder().encode(settings) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }
}
