import Foundation
import SwiftUI
import Combine
import LumaCleanCore

public enum LumaTab: String, CaseIterable, Identifiable {
    case dashboard = "Inicio"
    case flashClean = "Smart Scan"
    case uninstaller = "Desinstalador"
    case largeFiles = "Archivos Grandes"
    case duplicates = "Duplicados"
    case diskAnalyzer = "Analizador de Disco"
    case privacy = "Privacidad Web"
    case shredder = "Triturador"
    case toolkit = "Herramientas"
    case history = "Historial"
    case settings = "Ajustes y Logs"

    public var feature: AppFeature {
        switch self {
        case .dashboard: return .dashboard
        case .flashClean: return .smartScan
        case .uninstaller: return .uninstaller
        case .largeFiles: return .largeFiles
        case .duplicates: return .duplicates
        case .diskAnalyzer: return .diskAnalyzer
        case .privacy: return .privacy
        case .shredder: return .shredder
        case .toolkit: return .toolkit
        case .history: return .history
        case .settings: return .settings
        }
    }

    public var id: String { rawValue }
    
    public var icon: String {
        switch self {
        case .dashboard: return "house.fill"
        case .flashClean: return "sparkles"
        case .uninstaller: return "trash.circle.fill"
        case .largeFiles: return "doc.badge.arrow.up.fill"
        case .duplicates: return "square.on.square.fill"
        case .diskAnalyzer: return "chart.pie.fill"
        case .privacy: return "hand.raised.circle.fill"
        case .shredder: return "flame.circle.fill"
        case .toolkit: return "wrench.and.screwdriver.fill"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "slider.horizontal.3"
        }
    }
}

@MainActor
public final class LumaCleanViewModel: ObservableObject {
    @Published public var selectedTab: LumaTab = .flashClean
    @Published public var hasFDA: Bool = false
    @Published public var diskAccessSummary = "Comprobando acceso…"
    @Published public var diskAccessDetails = ""
    public var runningAppPath: String { Bundle.main.bundlePath }
    @Published public var confirmPaths: [String] = []
    public var diskPermission: PermissionState = .unknown
    /// Falso mientras la Papelera no se haya consultado.
    @Published public var trashChecked = false
    @Published public var dismissedPermissionBanners: Set<LumaTab> = []

    public var missingPermissions: [PermissionNeed] {
        PermissionCenter.missing(for: selectedTab.feature, disk: diskPermission)
    }

    /// Las pruebas de acceso se repiten al volver a la app o al pedirlo, no cada pocos segundos.
    public func refreshPermissions() {
        Task.detached(priority: .utility) { [weak self] in
            let access = SystemMetrics.shared.diskAccessReport()
            let inApps = SystemMetrics.shared.isInstalledInApplications
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.diskPermission = PermissionCenter.diskState(access.state)
                self.hasFDA = access.state == .available
                self.diskAccessSummary = access.summary
                self.diskAccessDetails = access.details
                self.isInstalledInApplications = inApps
                self.refreshSystemStats()
            }
            await self?.refreshNotificationPermission()
        }
    }
    public func showDiskAccessDetails() {
        alertMessage = "Copia en ejecución: \(runningAppPath)\n\n\(diskAccessSummary)\n\n\(diskAccessDetails)"
        showAlert = true
    }
    public func revealRunningApp() { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }

    @Published public var isInstalledInApplications: Bool = false
    @Published public var showOnboarding: Bool = false
    @Published public var isWindowVisible: Bool = true
    
    // Configuración activa; se carga de SettingsManager al iniciar.
    @Published public var dryRunMode: Bool = false
    @Published public var useTrash: Bool = true
    @Published public var language: String = "es"
    @Published public var whitelist: [String] = []
    @Published public var keepAliveInBackground: Bool = true
    @Published public var startAtLogin: Bool = false
    @Published public var startInBackground: Bool = true
    @Published public var showCloseWindowNotice: Bool = !SettingsManager.shared.settings.dismissedBackgroundNotice
    
    // Nuevos Ajustes V2
    @Published public var confirmBeforeDelete: Bool = true
    @Published public var confirmThresholdGB: Int = 5
    @Published public var autoCleanSchedule: String = "never"
    @Published public var historyRetentionDays: Int = 90
    @Published public var enableNotifications: Bool = true
    @Published public var showFreeSpaceInMenuBar: Bool = true
    @Published public var showMenuBarIcon: Bool = true
    @Published public var excludedVolumes: [String] = []
    
    // Modal de Confirmación Reforzada
    @Published public var showConfirmModal: Bool = false
    @Published public var confirmItemCount: Int = 0
    @Published public var confirmSizeBytes: Int64 = 0
    @Published public var confirmActionTitle: String = ""
    @Published public var confirmPermanentOverride = false
    public var onConfirmAction: (() -> Void)? = nil
    
    // Papelera y Vaciar Papelera Tolerante
    @Published public var showEmptyTrashConfirm: Bool = false
    @Published public var isEmptyingTrash: Bool = false
    @Published public var trashItemCount: Int = 0
    @Published public var trashAccessWarning = ""
    @Published public var trashLocations: [String] = []
@Published public var trashProgress: Double = 0.0
    @Published public var trashProgressText: String = ""
    
    // Sensores y Rendimiento
    @Published public var cpuTempCelsius: Double? = nil
    @Published public var isStartupLoading: Bool = false
    public let appLaunchDate = Date()
    
    // MARK: - Smart / Flash Clean State
    @Published public var isJunkScanning: Bool = false
    @Published public var isJunkCleaning: Bool = false
    @Published public var junkProgressText: String = ""
    @Published public var junkProgressValue: Double = 0.0
    @Published public var junkGroups: [LumaJunkGroup] = []
    @Published public var totalCleanedBytes: Int64 = 0
    @Published public var showCleanCompleted: Bool = false
    @Published public var junkSearchQuery: String = ""
    @Published public var selectedJunkCategoryFilter: LumaJunkCategory? = nil
    
    // MARK: - Uninstaller State
    @Published public var isAppScanning: Bool = false
    @Published public var appSearchQuery: String = ""
    @Published public var installedApps: [LumaAppInfo] = []
    @Published public var selectedApp: LumaAppInfo?
    @Published public var uninstalledMessage: String?
    
    // MARK: - Large Files State
    @Published public var isLargeScanning: Bool = false
    @Published public var largeFiles: [LumaLargeFileItem] = []
    @Published public var selectedLargeCategory: LumaLargeFileCategory = .all
    @Published public var minSizeMB: Int = 50
    
    // MARK: - Duplicates State
    @Published public var isDuplicateScanning: Bool = false
    @Published public var duplicateGroups: [LumaDuplicateGroup] = []
    @Published public var duplicateStrategy: DuplicateKeepStrategy = .keepOldest
    
    // MARK: - Startup Items State
    @Published public var startupItems: [LumaStartupItem] = []
    @Published public var isStartupChanging = false
    @Published public var showStartupSheet: Bool = false
    
    // MARK: - Disk Analyzer State
    @Published public var isDiskAnalyzing: Bool = false
    @Published public var diskRootNode: LumaDiskNode?
    @Published public var currentFolderNode: LumaDiskNode?
    @Published public var currentDiskBreadcrumbs: [LumaDiskNode] = []
    @Published public var isTreemapView: Bool = true
    @Published public var selectedDiskPreset: DiskAnalysisPreset = .fullVolume
    @Published public var analyzerUnreadablePaths: [String] = []
    @Published public var isDiskDrilling = false
    
    // MARK: - Privacy State
    @Published public var privacyItems: [LumaPrivacyItem] = []
    
    // MARK: - RAM Optimizer & Process Report State
    @Published public var runningProcesses: [ProcessMemoryInfo] = []
    @Published public var showRAMProcessModal: Bool = false
    @Published public var ramReport: RAMOptimizationReport? = nil
    @Published public var showRAMReportModal: Bool = false
    @Published public var isOptimizingRAM: Bool = false
    
    // MARK: - Toolkit & Live Hardware State
    @Published public var memoryStats: LumaMemoryStats?
    @Published public var diskStats: LumaDiskStats?
    @Published public var mountedVolumes: [LumaDiskStats] = []
    @Published public var selectedVolumeIDs: [LumaTab: String] = [:]
    public func selectedVolume(for tab: LumaTab) -> LumaDiskStats? {
        let id = selectedVolumeIDs[tab] ?? "/"
        return mountedVolumes.first { $0.id == id } ?? mountedVolumes.first { $0.id == "/" }
    }
    public var selectedVolume: LumaDiskStats? {
        get { selectedVolume(for: selectedTab) }
        set { selectedVolumeIDs[selectedTab] = newValue?.id ?? "/" }
    }
    @Published public var trashSizeBytes: Int64 = 0
    @Published public var showTrashNotice: Bool = false
    @Published public var alertMessage: String?
    @Published public var showAlert: Bool = false
    
    // Métricas en Vivo de Hardware
    @Published public var cpuLoadPercent: Double = 0.0
    @Published public var uploadSpeedText: String = "0 KB/s"
    @Published public var downloadSpeedText: String = "0 KB/s"
    @Published public var cpuTempText: String = "N/D"
    @Published public var fanSpeedText: String = "N/D"
    
    // Historial Agrupado (V2)
    @Published public var auditEntries: [AuditLogEntry] = []
    @Published public var auditSessions: [AuditSession] = []
    @Published public var historySearchQuery: String = ""
    @Published public var historyModuleFilter: String = "Todos"
    
    // Engines
    private let smartScan = SmartScanEngine()
    private let uninstaller = UninstallerEngine()
    private let largeFilesFinder = LargeFilesEngine()
    private let duplicateFinder = DuplicateEngine()
    private let startupEngine = StartupEngine()
    private let diskAnalyzer = DiskAnalyzerEngine()
    private let privacyEngine = PrivacyEngine()
    private let shredder = FileShredderEngine()
    private let metrics = SystemMetrics.shared
    private let hardwareEngine = HardwareMetricsEngine.shared
    private let ramOptimizer = RAMOptimizerEngine.shared
    private let loginItemService = LoginItemService.shared
    
    @Published public var notificationPermissionText = "Comprobando permiso…"
    @Published public var notificationsAllowed = false
    @Published public var updatingNotifications = false
    @Published public var updatingSchedule = false
    @Published public var scheduleStatus = ""
    @Published public var processedJunkBytes: Int64 = 0
    @Published public var scanIssues: [LumaTab: [ScanIssue]] = [:]
    @Published public var scanSummaries: [LumaTab: String] = [:]
    public var currentScanIssues: [ScanIssue] { scanIssues[selectedTab] ?? [] }
    private let scheduler = CleanScheduleService()
    private var maintenanceTimer: Timer?
    private var maintenanceRunning = false
    private var pendingScheduledReview = false
    private var isScheduledReview = false
    private var scanTasks: [LumaTab: Task<Void, Never>] = [:]
    private var periodicTimer: Timer?
    
    public init() {
        let s = SettingsManager.shared.settings
        self.mountedVolumes = metrics.getMountedVolumes()
        self.selectedVolumeIDs = [:]
        self.dryRunMode = s.dryRunMode
        self.useTrash = s.useTrash
        self.language = s.language
        self.whitelist = s.whitelist
        self.minSizeMB = s.minLargeFileSizeMB
        self.confirmBeforeDelete = s.confirmBeforeDelete
        self.confirmThresholdGB = s.confirmThresholdGB
        self.autoCleanSchedule = s.autoCleanSchedule
        self.historyRetentionDays = s.historyRetentionDays
        self.enableNotifications = s.enableNotifications
        self.showFreeSpaceInMenuBar = s.showFreeSpaceInMenuBar
        self.showMenuBarIcon = s.showMenuBarIcon
        self.excludedVolumes = s.excludedVolumes
        self.keepAliveInBackground = s.keepAliveInBackground
        self.startAtLogin = loginItemService.isEnabledInSystem
        self.startInBackground = s.startInBackground
        let access = metrics.diskAccessReport()
        self.diskPermission = PermissionCenter.diskState(access.state)
        self.hasFDA = access.state == .available
        self.diskAccessSummary = access.summary
        self.diskAccessDetails = access.details
        self.isInstalledInApplications = metrics.isInstalledInApplications
        self.showOnboarding = s.isFirstLaunch
        
        AuditLogger.shared.purgeOldEntries(olderThanDays: s.historyRetentionDays)
        refreshSystemStats()
        loadAuditLogs()
        startPeriodicRefresh()
loadStartupItems()
        if let notice = SettingsManager.shared.recoveryNotice {
            alertMessage = notice
            showAlert = true
        }
        // Al volver de Ajustes del Sistema se reflejan los permisos recién cambiados.
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshPermissions() }
        }
        NotificationService.shared.onReview = { [weak self] in
            self?.selectedTab = .flashClean
            if let self, self.junkGroups.isEmpty, !self.isJunkScanning {
                self.pendingScheduledReview = true
                self.startJunkScan()
            }
            AppDelegate.shared?.openMainWindow()
        }
        Task { await refreshNotificationPermission() }
        maintenanceTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in await self?.maintenanceTick() }
        }
        updateScheduleStatus()
    }

    deinit {
        periodicTimer?.invalidate()
        maintenanceTimer?.invalidate()
    }

    public func refreshNotificationPermission() async {
        let result = await NotificationService.shared.status()
        notificationsAllowed = result.allowed
        notificationPermissionText = result.text
    }

    private func updateScheduleStatus() {
        let date = scheduler.nextScheduledDate.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "pendiente"
        scheduleStatus = autoCleanSchedule == "never" ? "Desactivada" : "Próxima revisión: \(date). " + (scheduler.hasAgent ? "Puede abrir la app cerrada." : "Sin agente registrado; configura de nuevo la frecuencia.")
    }

    public func handleScheduledScanURL() {
        Task { await maintenanceTick(triggeredByLaunchd: true) }
    }

    private func maintenanceTick(triggeredByLaunchd: Bool = false) async {
        guard !maintenanceRunning, !updatingSchedule else { return }
        maintenanceRunning = true
        defer { maintenanceRunning = false }
        let settings = SettingsManager.shared.settings
        do {
            let memory = metrics.getMemoryStats()
            let disk = metrics.getDiskStats()
            try await NotificationService.shared.checkAlerts(memory: memory, disk: disk, settings: settings)
        } catch { notificationPermissionText = "No se pudo enviar la alerta: \(error.localizedDescription)" }
        guard !isJunkScanning && !isJunkCleaning && !showConfirmModal,
              junkGroups.isEmpty || showCleanCompleted else { return }
        do {
            if try scheduler.claimDue(CleanSchedule(rawValue: autoCleanSchedule) ?? .never, triggeredByLaunchd: triggeredByLaunchd) {
                selectedTab = .flashClean
                pendingScheduledReview = true
                startJunkScan()
            }
            updateScheduleStatus()
        } catch { scheduleStatus = "Error de programación: \(error.localizedDescription)" }
    }

    private func completedScheduledReview() {
        guard pendingScheduledReview else { return }
        pendingScheduledReview = false
        isScheduledReview = true
        if enableNotifications {
            Task {
                do { try await NotificationService.shared.send(id: "scheduled-review", title: "Revisión de limpieza lista", body: "Se analizaron \(ByteCountFormatter.string(fromByteCount: totalJunkSize, countStyle: .file)). Abre LumaClean para revisar y confirmar. No se borraron archivos.", review: true) }
                catch { notificationPermissionText = "No se pudo enviar el aviso: \(error.localizedDescription)" }
            }
        }
    }

    // MARK: - Navigation & Reset Actions (Section 2)
    
    public func selectTab(_ tab: LumaTab) {
        if tab == .flashClean && selectedTab == .flashClean {
            resetSmartScanToIdle()
        }
        selectedTab = tab
    }
    
    public func resetSmartScanToIdle() {
        scanTasks[.flashClean]?.cancel()
        pendingScheduledReview = false
        isScheduledReview = false
        if isJunkScanning { scanSummaries[.flashClean] = "Escaneo cancelado" }
showCleanCompleted = false
        isJunkScanning = false
        junkGroups = []
    }
    
    public func resetLargeFilesToIdle() {
        scanTasks[.largeFiles]?.cancel()
        if isLargeScanning { scanSummaries[.largeFiles] = "Escaneo cancelado" }
isLargeScanning = false
        largeFiles = []
    }
    
    public func resetDuplicatesToIdle() {
        scanTasks[.duplicates]?.cancel()
        if isDuplicateScanning { scanSummaries[.duplicates] = "Escaneo cancelado" }
isDuplicateScanning = false
        duplicateGroups = []
    }
    
    public func resetDiskAnalyzerToIdle() {
        scanTasks[.diskAnalyzer]?.cancel()
        if isDiskAnalyzing { scanSummaries[.diskAnalyzer] = "Escaneo cancelado" }
isDiskAnalyzing = false
        diskRootNode = nil
        currentFolderNode = nil
        currentDiskBreadcrumbs = []
    }
    
    // MARK: - Periodic & Instant System Refresh
    
    public func startPeriodicRefresh() {
        periodicTimer?.invalidate()
        periodicTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self = self, self.isWindowVisible else { return }
                self.refreshSystemStats()
                self.updateHardwareMetrics()
            }
        }
    }
    
    public func pausePolling() {
        isWindowVisible = false
        periodicTimer?.invalidate()
        periodicTimer = nil
    }
    
    public func resumePolling() {
        isWindowVisible = true
        startPeriodicRefresh()
        refreshSystemStats()
        updateHardwareMetrics()
    }
    
    public func refreshSystemStats() {
        guard isWindowVisible else { return }
        let readTrash = PermissionCenter.mayReadTrashInBackground(onboardingDone: !showOnboarding, disk: diskPermission)
        Task.detached(priority: .utility) { [weak self] in
            let mem = SystemMetrics.shared.getMemoryStats()
            let disk = SystemMetrics.shared.getDiskStats()
            let vols = SystemMetrics.shared.getMountedVolumes()
            let trash = readTrash ? SystemMetrics.shared.getTrashStats() : nil
            let trashIssues = readTrash ? SystemMetrics.shared.trashDiagnostics.issues : []

            await MainActor.run { [weak self] in
                guard let self = self else { return }
                withAnimation(.easeInOut(duration: 0.2)) {
                    self.memoryStats = mem
                    self.diskStats = disk
                    self.mountedVolumes = vols
                    for (tab, id) in self.selectedVolumeIDs where !vols.contains(where: { $0.id == id }) { self.selectedVolumeIDs[tab] = "/" }
                    if let trash {
                        self.trashSizeBytes = trash.totalBytes
                        self.trashItemCount = trash.count
                    }
                    self.trashChecked = self.trashChecked || trash != nil
self.trashAccessWarning = trashIssues.isEmpty ? "" : "Papelera: acceso parcial. Revisa los permisos de disco."
                }
            }
        }
    }
    
    public func updateHardwareMetrics() {
        guard isWindowVisible else { return }
        Task.detached(priority: .utility) { [weak self] in
            let sample = HardwareMetricsEngine.shared.recordSample()
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.cpuLoadPercent = sample.cpuUsagePercent
                self.uploadSpeedText = sample.formattedUploadSpeed
                self.downloadSpeedText = sample.formattedDownloadSpeed
                if let temp = sample.cpuTemperatureCelsius {
                    self.cpuTempText = String(format: "%.1f °C", temp)
                    self.cpuTempCelsius = temp
                } else {
                    self.cpuTempText = sample.thermalStateDescription
                    self.cpuTempCelsius = nil
                }
                self.fanSpeedText = sample.fanStatusText
            }
        }
    }
    
    // MARK: - App Uptime
    public var appUptimeString: String {
        let diff = Int(Date().timeIntervalSince(appLaunchDate))
        let hours = diff / 3600
        let minutes = (diff % 3600) / 60
        let seconds = diff % 60
        return String(format: "%02dh %02dm %02ds", hours, minutes, seconds)
    }
    
    // MARK: - Vaciar Papelera con Confirmación y Progreso en Vivo
    
    public func promptEmptyTrash() {
        Task.detached(priority: .utility) { [weak self] in
            let stats = SystemMetrics.shared.getTrashStats(forceRefresh: true)
            let issues = SystemMetrics.shared.trashDiagnostics.issues
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.trashItemCount = stats.count
                self.trashSizeBytes = stats.totalBytes
                self.trashLocations = SystemMetrics.shared.trashDirectories().map { $0.path }
                self.trashChecked = issues.isEmpty
                if stats.count == 0 && stats.totalBytes == 0 {
                    self.alertMessage = issues.isEmpty ? "No hay elementos accesibles en la Papelera (se aplican exclusiones)." : "No se pudo comprobar toda la Papelera.\n" + issues.map { "\($0.path): \($0.reason)" }.joined(separator: "\n")
                    self.showAlert = true
                } else {
                    self.showEmptyTrashConfirm = true
                }
            }
        }
    }
    
    public func confirmEmptyTrash() {
        // El diálogo permanece abierto para mostrar el progreso.
        guard !isEmptyingTrash else { return }
        isEmptyingTrash = true
        trashProgress = 0.0
        trashProgressText = "Iniciando vaciado de Papelera..."
        
        Task.detached(priority: .userInitiated) { [weak self] in
            let result = await SystemMetrics.shared.emptyTrash { current, total, name in
                Task { @MainActor [weak self] in
                    self?.trashProgress = total > 0 ? Double(current) / Double(total) : 1.0
                    self?.trashProgressText = "Eliminando (\(current)/\(total)): \(name)"
                }
            }
            
            await MainActor.run { [weak self] in
                self?.showEmptyTrashConfirm = false
            }
            // SwiftUI descarta una alerta presentada mientras se cierra el diálogo.
            try? await Task.sleep(nanoseconds: 400_000_000)
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.isEmptyingTrash = false
                self.refreshSystemStats()
                self.loadAuditLogs()
                
                if result.success {
                    let formatted = ByteCountFormatter.string(fromByteCount: result.freedBytes, countStyle: .file)
                    self.alertMessage = "\(result.message). Tamaño de archivos eliminados: \(formatted). El espacio disponible puede variar por snapshots y otras actividades."
                } else {
                    var msg = result.message
                    if !result.failedFiles.isEmpty {
                        msg += "\n\nArchivos omitidos:\n" + result.failedFiles.prefix(4).joined(separator: "\n")
                    }
                    self.alertMessage = msg
                }
                self.showAlert = true
            }
        }
    }
    
    public func emptyTrash() {
        promptEmptyTrash()
    }
    
    public func toggleCloseWindowNotice() {
        showCloseWindowNotice.toggle()
        SettingsManager.shared.update(dismissedBackgroundNotice: !showCloseWindowNotice)
    }
    
    public func completeOnboarding() {
        showOnboarding = false
        SettingsManager.shared.update(isFirstLaunch: false)
        refreshPermissions()
    }
    
    public func loadAuditLogs() {
        Task.detached(priority: .utility) { [weak self] in
            let logs = AuditLogger.shared.entries
            let sess = AuditLogger.shared.sessions
            await MainActor.run { [weak self] in
                self?.auditEntries = logs
                self?.auditSessions = sess
            }
        }
    }
    
    public func clearAuditLogs() {
        AuditLogger.shared.clear()
        loadAuditLogs()
    }
    
    public func purgeOldHistory(days: Int) {
        AuditLogger.shared.purgeOldEntries(olderThanDays: days)
        loadAuditLogs()
    }
    
    public func exportAuditLogCSV() -> URL? {
        let csv = AuditLogger.shared.exportToCSV()
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("LumaClean_Audit_\(Int(Date().timeIntervalSince1970)).csv")
        try? csv.write(to: tempURL, atomically: true, encoding: .utf8)
        return tempURL
    }
    
    // MARK: - Settings Updates
    public func toggleDryRun() {
        dryRunMode.toggle()
        SettingsManager.shared.update(dryRunMode: dryRunMode)
    }
    
    public func toggleTrash() {
        useTrash.toggle()
        SettingsManager.shared.update(useTrash: useTrash)
    }
    
    public func setLanguage(_ lang: String) {
        language = lang
        SettingsManager.shared.update(language: lang)
    }
    
    public func toggleStartAtLogin() {
        if startAtLogin {
            let result = loginItemService.disable()
            if !result.success { alertMessage = result.message; showAlert = true }
            startAtLogin = loginItemService.isEnabledInSystem
        } else {
            let result = loginItemService.enable()
            if !result.success { alertMessage = result.message; showAlert = true }
            startAtLogin = loginItemService.isEnabledInSystem
        }
        SettingsManager.shared.update(startAtLogin: startAtLogin)
    }
    
    public func setShowMenuBarIcon(_ value: Bool) {
        showMenuBarIcon = value
        SettingsManager.shared.update(showMenuBarIcon: value)
    }

    public func toggleKeepAliveInBackground() {
        keepAliveInBackground.toggle()
        SettingsManager.shared.update(keepAliveInBackground: keepAliveInBackground)
    }
    
    public func addWhitelistPath(_ path: String) {
        SettingsManager.shared.addWhitelistItem(path)
        whitelist = SettingsManager.shared.settings.whitelist
    }
    
    public func removeWhitelistPath(_ path: String) {
        SettingsManager.shared.removeWhitelistItem(path)
        whitelist = SettingsManager.shared.settings.whitelist
    }
    
    public func resetAllSettings() {
        guard !updatingSchedule else { return }
        let previousSchedule = autoCleanSchedule
        SettingsManager.shared.resetToDefaults()
        SettingsManager.shared.update(autoCleanSchedule: previousSchedule)
        let s = SettingsManager.shared.settings
        self.dryRunMode = s.dryRunMode
        self.useTrash = s.useTrash
        self.whitelist = s.whitelist
        self.confirmBeforeDelete = s.confirmBeforeDelete
        self.confirmThresholdGB = s.confirmThresholdGB
        self.autoCleanSchedule = s.autoCleanSchedule
        self.historyRetentionDays = s.historyRetentionDays
        self.enableNotifications = s.enableNotifications
        self.showFreeSpaceInMenuBar = s.showFreeSpaceInMenuBar
        self.showMenuBarIcon = s.showMenuBarIcon
        self.keepAliveInBackground = s.keepAliveInBackground
        self.excludedVolumes = s.excludedVolumes
        setAutoCleanSchedule("never")
        self.alertMessage = "Ajustes restablecidos; se está retirando la programación anterior."
        self.showAlert = true
    }
    
    public func toggleConfirmBeforeDelete() {
        confirmBeforeDelete.toggle()
        SettingsManager.shared.update(confirmBeforeDelete: confirmBeforeDelete)
    }
    
    public func setConfirmThresholdGB(_ val: Int) {
        confirmThresholdGB = val
        SettingsManager.shared.update(confirmThresholdGB: val)
    }
    
    public func setAutoCleanSchedule(_ value: String) {
        guard !updatingSchedule, let schedule = CleanSchedule(rawValue: value) else { return }
        updatingSchedule = true
        Task {
            defer { updatingSchedule = false }
            do {
                let scheduler = self.scheduler
                let bundle = Bundle.main.bundleURL
                try await Task.detached { try scheduler.configure(schedule, bundleURL: bundle) }.value
                autoCleanSchedule = value
                SettingsManager.shared.update(autoCleanSchedule: value)
                updateScheduleStatus()
            } catch { alertMessage = error.localizedDescription; showAlert = true }
        }
    }

    public func setHistoryRetentionDays(_ days: Int) {
        historyRetentionDays = days
        SettingsManager.shared.update(historyRetentionDays: days)
        purgeOldHistory(days: days)
    }
    
    public func toggleNotifications() {
        guard !updatingNotifications else { return }
        if enableNotifications && notificationsAllowed {
            enableNotifications = false
            SettingsManager.shared.update(enableNotifications: false)
            return
        }
        updatingNotifications = true
        Task {
            defer { updatingNotifications = false }
            do { enableNotifications = try await NotificationService.shared.request() }
            catch { enableNotifications = false; alertMessage = error.localizedDescription; showAlert = true }
            SettingsManager.shared.update(enableNotifications: enableNotifications)
            await refreshNotificationPermission()
        }
    }

    public func addExcludedVolume(_ vol: String) {
        var vols = excludedVolumes
        let trimmed = vol.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !vols.contains(trimmed) else { return }
        vols.append(trimmed)
        excludedVolumes = vols
        SettingsManager.shared.update(excludedVolumes: vols)
    }
    
    public func removeExcludedVolume(_ vol: String) {
        excludedVolumes.removeAll { $0 == vol }
        SettingsManager.shared.update(excludedVolumes: excludedVolumes)
    }
    
    public func exportSettingsJSON() -> String? {
        return SettingsManager.shared.exportSettingsJSON()
    }
    
    public func importSettingsJSON(_ json: String) -> Bool {
        guard !updatingSchedule else { return false }
        let previousSchedule = autoCleanSchedule
        let success = SettingsManager.shared.importSettingsJSON(json)
        if success {
            let s = SettingsManager.shared.settings
            self.dryRunMode = s.dryRunMode
            self.useTrash = s.useTrash
            self.whitelist = s.whitelist
            self.confirmBeforeDelete = s.confirmBeforeDelete
            self.confirmThresholdGB = s.confirmThresholdGB
            self.autoCleanSchedule = s.autoCleanSchedule
            self.historyRetentionDays = s.historyRetentionDays
            self.enableNotifications = s.enableNotifications
            self.showFreeSpaceInMenuBar = s.showFreeSpaceInMenuBar
            self.showMenuBarIcon = s.showMenuBarIcon
            self.excludedVolumes = s.excludedVolumes
            self.autoCleanSchedule = previousSchedule
            SettingsManager.shared.update(autoCleanSchedule: previousSchedule)
            setAutoCleanSchedule(s.autoCleanSchedule)
            Task { await refreshNotificationPermission() }
            self.alertMessage = "Configuración importada; se está verificando el registro de la programación."
            self.showAlert = true
        }
        return success
    }
    
    public func openSystemSettings(for pane: String) {
        let urlString: String
        switch pane {
        case "fda":
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
        case "appManagement":
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles"
        case "accessibility":
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        case "notifications":
            urlString = "x-apple.systempreferences:com.apple.preference.notifications"
        default:
            urlString = "x-apple.systempreferences:"
        }
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }
    
    public var activeThreadCount: Int {
        var count: mach_msg_type_number_t = 0
        var threadList: thread_act_array_t?
        let kr = task_threads(mach_task_self_, &threadList, &count)
        if kr == KERN_SUCCESS, let list = threadList {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: list)), vm_size_t(count * UInt32(MemoryLayout<thread_t>.stride)))
            return Int(count)
        }
        return 1
    }
    
    public var appMemoryRSSBytes: UInt64 {
        let pid = ProcessInfo.processInfo.processIdentifier
        return RAMOptimizerEngine.shared.getProcessMemory(pid: pid)
    }
    
    public var auditDatabaseSizeFormatted: String {
        ByteCountFormatter.string(fromByteCount: AuditLogger.shared.logDatabaseSizeBytes, countStyle: .file)
    }
    
    // MARK: - Smart Clean Actions (Purga inmediata)
    public func startJunkScan() {
        guard !isJunkScanning && !isJunkCleaning else { return }
        isJunkScanning = true
        junkGroups = []
        showCleanCompleted = false
        
        scanSummaries[.flashClean] = nil
        scanIssues[.flashClean] = []
        scanTasks[.flashClean] = Task {
            let groups = await smartScan.scan { [weak self] msg, prog in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = msg
                    self?.junkProgressValue = prog
                }
            }
            guard !Task.isCancelled else { return }
            self.scanIssues[.flashClean] = smartScan.diagnostics.issues
            self.scanSummaries[.flashClean] = "Escaneo finalizado: \(groups.flatMap { $0.items }.count) elementos. Los tamaños pueden ser parciales si hay rutas omitidas."
            self.junkGroups = groups
            self.isJunkScanning = false
            self.completedScheduledReview()
        }
    }
    
    public var totalJunkSize: Int64 {
        junkGroups.reduce(0) { $0 + $1.totalSize }
    }
    
    public var selectedJunkSize: Int64 {
        junkGroups.reduce(0) { $0 + $1.selectedSize }
    }
    
    public var allJunkItemsFiltered: [LumaJunkItem] {
        var items = junkGroups.flatMap { $0.items }
        if let cat = selectedJunkCategoryFilter {
            items = items.filter { $0.category == cat }
        }
        if !junkSearchQuery.isEmpty {
            items = items.filter {
                $0.name.localizedCaseInsensitiveContains(junkSearchQuery) ||
                $0.url.path.localizedCaseInsensitiveContains(junkSearchQuery)
            }
        }
        return items
    }
    
    public func toggleJunkItemSelection(_ itemID: UUID) {
        for gIndex in 0..<junkGroups.count {
            for iIndex in 0..<junkGroups[gIndex].items.count {
                if junkGroups[gIndex].items[iIndex].id == itemID {
                    junkGroups[gIndex].items[iIndex].isSelected.toggle()
                    return
                }
            }
        }
    }
    
    public func requestCleanConfirmation() {
        let allItems = junkGroups.flatMap { $0.items }.filter { $0.isSelected }
        guard !allItems.isEmpty else { return }
        
        confirmItemCount = allItems.count
        confirmSizeBytes = selectedJunkSize
        let isLarge = selectedJunkSize > Int64(confirmThresholdGB) * 1024 * 1024 * 1024
        
        confirmPermanentOverride = false
        confirmPaths = allItems.map { $0.url.path }
        confirmActionTitle = dryRunMode ? "Simular Limpieza Rápida" :
            (useTrash ? "Mover a la Papelera" : (isLarge ? "⚠️ Purga Definitiva (> \(confirmThresholdGB) GB)" : "Purga Definitiva Inmediata"))
        
        confirmPermanentOverride = allItems.contains { $0.category == .trash }
        if confirmPermanentOverride { confirmActionTitle += " (incluye vaciado permanente de Papelera)" }
        onConfirmAction = { [weak self] in
            self?.executeCleanJunk(items: allItems)
        }
        
        if confirmBeforeDelete || isScheduledReview || confirmPermanentOverride || (!useTrash && !dryRunMode) {
            showConfirmModal = true
        } else {
            executeCleanJunk(items: allItems)
        }
    }
    
    private func executeCleanJunk(items: [LumaJunkItem]) {
        guard !isJunkCleaning else { return }
        isJunkCleaning = true
        
        Task {
            let (cleaned, realFreed, errors) = await smartScan.clean(items: items) { [weak self] item, progress in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = "Limpiando \(item.name)..."
                    self?.junkProgressValue = progress
                }
            }
            self.processedJunkBytes = cleaned
            self.totalCleanedBytes = self.dryRunMode ? 0 : realFreed
            if !self.dryRunMode {
                for index in self.junkGroups.indices {
                    self.junkGroups[index].items.removeAll {
                        !FileManager.default.fileExists(atPath: $0.url.path)
                    }
                }
                self.junkGroups.removeAll { $0.items.isEmpty }
            }
            if !errors.isEmpty {
                self.alertMessage = OperationSummary.message(bytes: cleaned, errors: errors, settings: SettingsManager.shared.settings)
                self.showAlert = true
            }
            self.isJunkCleaning = false
            // Sin nada procesado y con errores no se muestra la pantalla de "completado".
            self.showCleanCompleted = errors.isEmpty || cleaned > 0
            
            // Si el destino es definitivo, no mostramos banner de papelera
            self.showTrashNotice = self.useTrash && !self.dryRunMode && cleaned > 0
            
            self.refreshSystemStats()
            self.loadAuditLogs()
        }
    }
    
    // MARK: - Uninstaller Actions (Completa y Procesos)
    public func startAppScan() {
        guard !isAppScanning else { return }
        isAppScanning = true
        
        Task {
            let apps = await uninstaller.scanInstalledApps { [weak self] msg, _ in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = msg
                }
            }
            guard !Task.isCancelled else { return }
            self.scanIssues[.uninstaller] = uninstaller.diagnostics.issues
            self.scanSummaries[.uninstaller] = "Escaneo finalizado: \(apps.count) aplicaciones; los residuos compartidos requieren selección explícita."
            self.installedApps = apps
            self.selectedApp = apps.first
            self.isAppScanning = false
        }
    }
    
    public var filteredApps: [LumaAppInfo] {
        if appSearchQuery.isEmpty { return installedApps }
        return installedApps.filter {
            $0.name.localizedCaseInsensitiveContains(appSearchQuery) ||
            $0.id.localizedCaseInsensitiveContains(appSearchQuery)
        }
    }
    
    public func toggleAppFile(_ id: UUID) {
        guard var app = selectedApp, let index = app.relatedFiles.firstIndex(where: { $0.id == id }),
              !app.relatedFiles[index].requiresAdmin, !app.isProtectedSystemApp else { return }
        app.relatedFiles[index].isSelected.toggle()
        selectedApp = app
        if let i = installedApps.firstIndex(where: { $0.id == app.id }) { installedApps[i] = app }
    }

    public func requestUninstallConfirmation(app: LumaAppInfo) {
        let selectedFiles = app.relatedFiles.filter { $0.isSelected }
        confirmItemCount = selectedFiles.count
        confirmSizeBytes = selectedFiles.reduce(0) { $0 + $1.size }
        confirmPermanentOverride = false
        confirmPaths = selectedFiles.map { $0.url.path }
        confirmActionTitle = "Desinstalar '\(app.name)'"
        onConfirmAction = { [weak self] in
            self?.executeUninstall(app: app)
        }
        showConfirmModal = true
    }
    
    private func executeUninstall(app: LumaAppInfo) {
        Task {
            let (cleaned, errors, procs) = await uninstaller.uninstall(app: app)
            if !self.dryRunMode && !FileManager.default.fileExists(atPath: app.bundleURL.path) {
                self.installedApps.removeAll { $0.id == app.id }
                self.selectedApp = self.installedApps.first
            }
            
            var msg = "'\(app.name)': " + OperationSummary.message(bytes: cleaned, errors: errors, settings: SettingsManager.shared.settings)
            if procs > 0 {
                msg += "\n\nSe finalizaron \(procs) procesos."
            }
            if !errors.isEmpty && !self.dryRunMode && FileManager.default.fileExists(atPath: app.bundleURL.path) {
                msg += "\n\nSi macOS bloqueó la eliminación, permite LumaClean en Ajustes > Privacidad y seguridad > Gestión de apps."
            }
            self.alertMessage = msg
            self.showAlert = true
            
            self.showTrashNotice = self.useTrash && !self.dryRunMode
            self.refreshSystemStats()
            self.loadAuditLogs()
        }
    }
    
    public func cleanAppCacheOnly(app: LumaAppInfo) {
        let files = app.relatedFiles.filter { $0.isCacheData }
        guard !files.isEmpty else { return }
        confirmPermanentOverride = false
        confirmItemCount = files.count
        confirmSizeBytes = files.reduce(0) { $0 + $1.size }
        confirmPaths = files.map { $0.url.path }
        confirmActionTitle = "Limpiar caché de '\(app.name)'"
        onConfirmAction = { [weak self] in self?.executeAppCacheClean(app: app) }
        showConfirmModal = true
    }

    private func executeAppCacheClean(app: LumaAppInfo) {
        Task {
            let (cleaned, errors) = await uninstaller.cleanAppCacheOnly(app: app)
            self.alertMessage = "Caché de \(app.name). " + OperationSummary.message(bytes: cleaned, errors: errors, settings: SettingsManager.shared.settings)
            self.showAlert = true
            self.refreshSystemStats()
            self.loadAuditLogs()
            self.startAppScan()
        }
    }
    
    // MARK: - Large Files Actions
    public func startLargeFilesScan() {
        guard !isLargeScanning else { return }
        isLargeScanning = true
        largeFiles = []
        
        scanSummaries[.largeFiles] = nil
        scanIssues[.largeFiles] = []
        scanTasks[.largeFiles] = Task {
            let bytes = Int64(minSizeMB) * 1024 * 1024
            let root = SystemMetrics.scanRoot(for: self.selectedVolume(for: .largeFiles)?.volumeURL)
            let files = await largeFilesFinder.scan(rootURL: root, minSizeBytes: bytes) { [weak self] msg, _ in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = msg
                }
            }
            guard !Task.isCancelled else { return }
            self.scanIssues[.largeFiles] = largeFilesFinder.diagnostics.issues
            self.scanSummaries[.largeFiles] = "Escaneo finalizado: \(files.count) archivos encontrados."
            self.largeFiles = files
            self.isLargeScanning = false
        }
    }
    
    public var filteredLargeFiles: [LumaLargeFileItem] {
        if selectedLargeCategory == .all { return largeFiles }
        return largeFiles.filter { $0.category == selectedLargeCategory }
    }
    
    public func deleteLargeFiles() {
        let selected = largeFiles.filter { $0.isSelected }
        confirmItemCount = selected.count
        confirmSizeBytes = selected.reduce(0) { $0 + $1.size }
        confirmPermanentOverride = false
        confirmPaths = selected.map { $0.url.path }
        confirmActionTitle = "Eliminar archivos grandes seleccionados"
        onConfirmAction = { [weak self] in
            Task { [weak self] in
                guard let self = self else { return }
                let (cleaned, errors) = await self.largeFilesFinder.delete(items: selected)
                if !self.dryRunMode {
                    self.largeFiles.removeAll { !FileManager.default.fileExists(atPath: $0.url.path) }
                }
                self.alertMessage = OperationSummary.message(bytes: cleaned, errors: errors, settings: SettingsManager.shared.settings)
self.showAlert = true
                self.showTrashNotice = self.useTrash && !self.dryRunMode
                self.refreshSystemStats()
                self.loadAuditLogs()
            }
        }
        showConfirmModal = true
    }
    
    // MARK: - Duplicate Files Actions
    public func startDuplicateScan() {
        guard !isDuplicateScanning else { return }
        isDuplicateScanning = true
        duplicateGroups = []
        
        scanSummaries[.duplicates] = nil
        scanIssues[.duplicates] = []
        scanTasks[.duplicates] = Task {
            let root = SystemMetrics.scanRoot(for: self.selectedVolume(for: .duplicates)?.volumeURL)
            var groups = await duplicateFinder.scan(in: root) { [weak self] msg, _ in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = msg
                }
            }
            guard !Task.isCancelled else { return }
            self.scanIssues[.duplicates] = duplicateFinder.diagnostics.issues
            self.scanSummaries[.duplicates] = "Escaneo finalizado: \(groups.count) grupos de duplicados."
            for i in 0..<groups.count {
                groups[i].applyStrategy(self.duplicateStrategy)
            }
            self.duplicateGroups = groups
            self.isDuplicateScanning = false
        }
    }
    
    public func applyDuplicateStrategy(_ strategy: DuplicateKeepStrategy) {
        self.duplicateStrategy = strategy
        for i in 0..<duplicateGroups.count {
            duplicateGroups[i].applyStrategy(strategy)
        }
    }
    
    public var selectedDuplicateSize: Int64 {
        duplicateGroups.reduce(0) { $0 + $1.selectedSize }
    }

    public var selectedDuplicateCount: Int {
        duplicateGroups.reduce(0) { $0 + $1.items.filter { $0.isSelected }.count }
    }

    public func setAllDuplicateCopiesSelected(_ selected: Bool) {
        for i in duplicateGroups.indices {
            if selected { duplicateGroups[i].selectCopies() }
            else { for j in duplicateGroups[i].items.indices { duplicateGroups[i].items[j].isSelected = false } }
        }
    }
    
    public func deleteDuplicates() {
        let groupsToDelete = duplicateGroups
        let allItems = groupsToDelete.flatMap { $0.items }.filter { $0.isSelected && !$0.isOriginal }
        guard !allItems.isEmpty else { return }
        confirmItemCount = allItems.count
        confirmSizeBytes = allItems.reduce(0) { $0 + $1.size }
        confirmPermanentOverride = false
        confirmPaths = allItems.map { $0.url.path }
        confirmActionTitle = "Eliminar copias duplicadas seleccionadas"
        onConfirmAction = { [weak self] in
            Task { [weak self] in
                guard let self = self else { return }
                let (cleaned, errors) = await self.duplicateFinder.delete(groups: groupsToDelete)
                if !self.dryRunMode {
                    for index in self.duplicateGroups.indices {
                        self.duplicateGroups[index].items.removeAll {
                            !FileManager.default.fileExists(atPath: $0.url.path)
                        }
                    }
                    self.duplicateGroups.removeAll { $0.items.count < 2 }
                }
                self.alertMessage = OperationSummary.message(bytes: cleaned, errors: errors, settings: SettingsManager.shared.settings)
                self.showAlert = true
                self.showTrashNotice = self.useTrash && !self.dryRunMode
                self.refreshSystemStats()
                self.loadAuditLogs()
            }
        }
        showConfirmModal = true
    }
    
    // MARK: - Startup Items Actions (Activar / Desactivar / Purgar)
    public func loadStartupItems() {
        isStartupLoading = true
        Task.detached(priority: .userInitiated) { [weak self] in
            let engine = StartupEngine()
            let items = engine.listStartupItems()
            let issues = engine.diagnostics.issues
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.startupItems = items
                if !issues.isEmpty { self.alertMessage = "Listado de inicio parcial:\n" + issues.map { "\($0.path): \($0.reason)" }.joined(separator: "\n"); self.showAlert = true }
                self.isStartupLoading = false
            }
        }
    }
    
    public func toggleStartupItem(_ item: LumaStartupItem) {
        guard !isStartupChanging else { return }
        isStartupChanging = true
        Task {
            defer { isStartupChanging = false }
            let result = await Task.detached { StartupEngine().toggleItem(item, enable: !item.isEnabled) }.value
            self.alertMessage = result.message
            self.showAlert = true
            loadStartupItems(); loadAuditLogs()
        }
    }

    public func deleteStartupItem(_ item: LumaStartupItem) {
        guard !isStartupChanging else { return }
        if item.itemType == .systemDaemon || item.itemType == .systemAgent {
            let alert = NSAlert()
            alert.messageText = dryRunMode ? "Simular eliminación de servicio del sistema" : "Eliminar servicio del sistema permanentemente"
            alert.informativeText = "\(item.plistURL.path)\nSe descargará el servicio y se eliminará su plist sin Papelera. Acción irreversible. macOS solicitará autorización de administrador. Para una operación reversible, desactiva el servicio en lugar de eliminarlo."
            alert.addButton(withTitle: dryRunMode ? "Simular" : "Eliminar permanentemente")
            alert.addButton(withTitle: "Cancelar")
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            isStartupChanging = true
            Task {
                defer { isStartupChanging = false }
                let settings = SettingsManager.shared.settings
                let result = await Task.detached { AdministratorService().perform(item, action: .remove, settings: settings) }.value
                alertMessage = result.message; showAlert = true
                loadStartupItems(); loadAuditLogs()
            }
            return
        }
        confirmItemCount = 1
        confirmSizeBytes = 0
        confirmPermanentOverride = false
        confirmActionTitle = "Eliminar Servicio '\(item.name)'"
        onConfirmAction = { [weak self] in
            guard let self = self, !self.isStartupChanging else { return }
            self.isStartupChanging = true
            Task {
                defer { self.isStartupChanging = false }
                let res = await Task.detached { StartupEngine().deleteItem(item) }.value
                self.alertMessage = res.message
                self.showAlert = true
                self.loadStartupItems(); self.loadAuditLogs()
            }
        }
        showConfirmModal = true
    }
    
    // MARK: - Disk Analyzer Actions (Todo el Volumen)
    public func startDiskAnalysis() {
        guard !isDiskAnalyzing else { return }
        isDiskAnalyzing = true
        diskRootNode = nil
        currentFolderNode = nil
        currentDiskBreadcrumbs = []
        analyzerUnreadablePaths = []
        
        let root = selectedDiskPreset.resolveURL()
        
        scanSummaries[.diskAnalyzer] = nil
        scanIssues[.diskAnalyzer] = []
        scanTasks[.diskAnalyzer] = Task {
            let node = await diskAnalyzer.analyze(rootURL: root) { [weak self] msg, _ in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = msg
                }
            }
            guard !Task.isCancelled else { return }
            self.scanIssues[.diskAnalyzer] = diskAnalyzer.diagnostics.issues
            self.scanSummaries[.diskAnalyzer] = "Análisis finalizado; tamaños de los archivos accesibles."
            self.diskRootNode = node
            self.currentFolderNode = node
            if let n = node {
                self.currentDiskBreadcrumbs = [n]
            }
            self.analyzerUnreadablePaths = self.diskAnalyzer.unreadablePaths
            self.isDiskAnalyzing = false
        }
    }
    
    /// El análisis inicial llega a tres niveles; los siguientes se calculan al entrar.
    public func drillDown(into node: LumaDiskNode) {
        guard node.isDirectory && !node.isPermissionDenied else { return }
        if !node.children.isEmpty {
            currentFolderNode = node
            currentDiskBreadcrumbs.append(node)
            return
        }
        guard node.sizeBytes > 0 else { return }
        let parent = currentFolderNode?.id
        scanSummaries[.diskAnalyzer] = "Examinando \(node.name)…"
        scanTasks[.diskAnalyzer]?.cancel()
        isDiskDrilling = true
        scanTasks[.diskAnalyzer] = Task {
            defer { self.isDiskDrilling = false }
            let engine = DiskAnalyzerEngine()
            let loaded = await engine.analyze(rootURL: node.url, maxDepth: 1) { _, _ in }
            guard !Task.isCancelled, self.currentFolderNode?.id == parent else { return }
            self.scanIssues[.diskAnalyzer] = engine.diagnostics.issues
            self.scanSummaries[.diskAnalyzer] = "Análisis finalizado; tamaños de los archivos accesibles."
            if let loaded, !loaded.children.isEmpty {
                self.currentFolderNode = loaded
                self.currentDiskBreadcrumbs.append(loaded)
            }
        }
    }
    
    public func navigateBreadcrumb(to index: Int) {
        guard index >= 0 && index < currentDiskBreadcrumbs.count else { return }
        currentFolderNode = currentDiskBreadcrumbs[index]
        currentDiskBreadcrumbs = Array(currentDiskBreadcrumbs.prefix(index + 1))
    }
    
    public func deleteDiskNode(_ node: LumaDiskNode) {
        confirmItemCount = 1
        confirmSizeBytes = node.sizeBytes
        confirmPermanentOverride = false
        confirmPaths = [node.url.path]
        confirmActionTitle = "Eliminar '\(node.name)'"
        onConfirmAction = { [weak self] in
            Task { [weak self] in
                guard let self = self else { return }
                let (success, msg, freed) = await self.diskAnalyzer.deleteItem(at: node.url, snapshot: node.snapshot)
                if success {
                    self.alertMessage = "\(msg). Procesados \(ByteCountFormatter.string(fromByteCount: freed, countStyle: .file))."
                    self.showTrashNotice = self.useTrash && !self.dryRunMode
                    self.startDiskAnalysis()
                } else {
                    self.alertMessage = msg
                }
                self.showAlert = true
                self.refreshSystemStats()
                self.loadAuditLogs()
            }
        }
        showConfirmModal = true
    }
    
    public func revealInFinder(url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
    
    // MARK: - Privacy Actions
    public func scanPrivacy() {
        privacyItems = privacyEngine.scanPrivacyTraces()
        scanIssues[.privacy] = privacyEngine.diagnostics.issues
        scanSummaries[.privacy] = "Escaneo finalizado: \(privacyItems.count) elementos encontrados."
    }
    
    public func cleanPrivacy() {
        let selected = privacyItems.filter { $0.isSelected }
        confirmItemCount = selected.count
        confirmSizeBytes = selected.reduce(0) { $0 + $1.size }
        confirmPermanentOverride = true
        confirmPaths = selected.map { $0.url.path }
        confirmActionTitle = "Eliminar rastros de privacidad seleccionados"
        onConfirmAction = { [weak self] in
            Task { [weak self] in
                guard let self = self else { return }
                let (cleaned, errors) = await self.privacyEngine.clean(items: selected)
                if !self.dryRunMode {
                    self.privacyItems.removeAll { !FileManager.default.fileExists(atPath: $0.url.path) }
                }
                self.alertMessage = OperationSummary.message(bytes: cleaned, errors: errors, settings: SettingsManager.shared.settings, permanently: true)
                self.showAlert = true
                self.refreshSystemStats()
                self.loadAuditLogs()
            }
        }
        showConfirmModal = true
    }
    
    // MARK: - Shredder Action
    public func shredFile(url: URL) {
        let alert = NSAlert()
        alert.messageText = dryRunMode ? "Simular sobrescritura" : "Sobrescribir y eliminar permanentemente"
        alert.informativeText = "\(url.path)\nEsta operación omite la Papelera. No garantiza eliminación física en SSD, snapshots o respaldos."
        alert.addButton(withTitle: dryRunMode ? "Simular" : "Sobrescribir y eliminar")
        alert.addButton(withTitle: "Cancelar")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        Task {
            let result = await Task.detached { FileShredderEngine().shred(url: url) }.value
            alertMessage = result.message; showAlert = true
            refreshSystemStats(); loadAuditLogs()
        }
    }

    // MARK: - RAM: el usuario elige qué cerrar
    public func prepareRAMOptimization() {
        self.runningProcesses = ramOptimizer.snapshotProcesses(whitelist: whitelist)
        self.showRAMProcessModal = true
    }

    public func executeRAMOptimization() {
        let selectedPIDs = Set(runningProcesses.filter { $0.isSelected }.map { $0.id })
        guard !selectedPIDs.isEmpty, !isOptimizingRAM else { return }
        self.showRAMProcessModal = false
        self.isOptimizingRAM = true

        Task {
            let report = await self.ramOptimizer.optimizeMemory(selectedPIDs: selectedPIDs, dryRun: self.dryRunMode)
            self.ramReport = report
            self.isOptimizingRAM = false
            self.showRAMReportModal = true
            self.refreshSystemStats()
            self.loadAuditLogs()
        }
    }

    public func flushDNS() {
        Task {
            let result = await metrics.flushDNS()
            var msg = result.message
            if result.needsAdmin {
                let alert = NSAlert()
                alert.messageText = "Completar el vaciado de DNS"
                alert.informativeText = "Reiniciar mDNSResponder requiere la contraseña de administrador. Se pide solo para esta operación."
                alert.addButton(withTitle: "Continuar")
                alert.addButton(withTitle: "Ahora no")
                if alert.runModal() == .alertFirstButtonReturn {
                    msg = await Task.detached { AdministratorService().restartDNSResponder().message }.value
                }
            }
            self.alertMessage = msg
            self.showAlert = true
            self.loadAuditLogs()
        }
    }
}
