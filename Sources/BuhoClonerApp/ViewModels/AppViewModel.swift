import Foundation
import SwiftUI
import BuhoClonerCore

public enum AppTab: String, CaseIterable, Identifiable {
    case flashClean = "Flash Clean"
    case uninstaller = "Desinstalador"
    case largeFiles = "Archivos Grandes"
    case duplicates = "Duplicados"
    case startup = "Inicio"
    case toolkit = "Herramientas"
    
    public var id: String { rawValue }
    
    public var icon: String {
        switch self {
        case .flashClean: return "bolt.circle.fill"
        case .uninstaller: return "trash.circle.fill"
        case .largeFiles: return "doc.badge.arrow.up.fill"
        case .duplicates: return "square.on.square.fill"
        case .startup: return "gearshape.circle.fill"
        case .toolkit: return "wrench.and.screwdriver.fill"
        }
    }
}

@MainActor
public final class AppViewModel: ObservableObject {
    @Published public var selectedTab: AppTab = .flashClean
    
    // MARK: - Flash Clean State
    @Published public var isJunkScanning: Bool = false
    @Published public var isJunkCleaning: Bool = false
    @Published public var junkProgressText: String = ""
    @Published public var junkProgressValue: Double = 0.0
    @Published public var junkGroups: [ScannedCategoryGroup] = []
    @Published public var totalCleanedBytes: Int64 = 0
    @Published public var showCleanCompleted: Bool = false
    
    // MARK: - Uninstaller State
    @Published public var isAppScanning: Bool = false
    @Published public var appSearchQuery: String = ""
    @Published public var installedApps: [InstalledAppInfo] = []
    @Published public var selectedApp: InstalledAppInfo?
    @Published public var uninstalledMessage: String?
    
    // MARK: - Large Files State
    @Published public var isLargeScanning: Bool = false
    @Published public var largeFiles: [LargeFileItem] = []
    @Published public var selectedLargeCategory: LargeFileCategory = .all
    @Published public var minSizeMB: Int = 50
    
    // MARK: - Duplicates State
    @Published public var isDuplicateScanning: Bool = false
    @Published public var duplicateGroups: [DuplicateGroup] = []
    
    // MARK: - Startup Items State
    @Published public var startupItems: [StartupItem] = []
    
    // MARK: - Toolkit State
    @Published public var memoryInfo: MemoryInfo?
    @Published public var diskInfo: DiskStorageInfo?
    @Published public var toolkitAlertMessage: String?
    @Published public var showAlert: Bool = false
    
    // Engines
    private let junkCleaner = JunkCleaner()
    private let appUninstaller = AppUninstaller()
    private let largeFilesFinder = LargeFilesFinder()
    private let duplicateFinder = DuplicateFinder()
    private let startupManager = StartupManager()
    private let systemToolkit = SystemToolkit()
    
    public init() {
        refreshSystemStats()
    }
    
    public func refreshSystemStats() {
        self.memoryInfo = systemToolkit.getMemoryInfo()
        self.diskInfo = systemToolkit.getDiskInfo()
    }
    
    // MARK: - Flash Clean Actions
    public func startJunkScan() {
        guard !isJunkScanning else { return }
        isJunkScanning = true
        junkGroups = []
        showCleanCompleted = false
        
        Task {
            let groups = await junkCleaner.scan { [weak self] message, progress in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = message
                    self?.junkProgressValue = progress
                }
            }
            self.junkGroups = groups
            self.isJunkScanning = false
        }
    }
    
    public var totalJunkSize: Int64 {
        junkGroups.reduce(0) { $0 + $1.totalSize }
    }
    
    public var selectedJunkSize: Int64 {
        junkGroups.reduce(0) { $0 + $1.selectedSize }
    }
    
    public func cleanSelectedJunk() {
        guard !isJunkCleaning else { return }
        isJunkCleaning = true
        
        let allItems = junkGroups.flatMap { $0.items }
        
        Task {
            let (cleaned, _) = await junkCleaner.clean(items: allItems) { [weak self] item, progress in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = "Eliminando \(item.name)..."
                    self?.junkProgressValue = progress
                }
            }
            
            self.totalCleanedBytes = cleaned
            self.junkGroups = []
            self.isJunkCleaning = false
            self.showCleanCompleted = true
            self.refreshSystemStats()
        }
    }
    
    // MARK: - Uninstaller Actions
    public func startAppScan() {
        guard !isAppScanning else { return }
        isAppScanning = true
        
        Task {
            let apps = await appUninstaller.scanInstalledApps { [weak self] msg, prog in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = msg
                }
            }
            self.installedApps = apps
            self.selectedApp = apps.first
            self.isAppScanning = false
        }
    }
    
    public var filteredApps: [InstalledAppInfo] {
        if appSearchQuery.isEmpty {
            return installedApps
        }
        return installedApps.filter {
            $0.name.localizedCaseInsensitiveContains(appSearchQuery) ||
            $0.id.localizedCaseInsensitiveContains(appSearchQuery)
        }
    }
    
    public func uninstallSelectedApp() {
        guard let app = selectedApp else { return }
        Task {
            let (cleaned, _) = await appUninstaller.uninstall(app: app)
            self.installedApps.removeAll { $0.id == app.id }
            self.selectedApp = self.installedApps.first
            self.uninstalledMessage = "Se liberaron \(ByteCountFormatter.string(fromByteCount: cleaned, countStyle: .file)) desinstalando \(app.name)"
            self.refreshSystemStats()
        }
    }
    
    // MARK: - Large Files Actions
    public func startLargeFilesScan() {
        guard !isLargeScanning else { return }
        isLargeScanning = true
        largeFiles = []
        
        Task {
            let bytes = Int64(minSizeMB) * 1024 * 1024
            let files = await largeFilesFinder.scan(minSizeBytes: bytes) { [weak self] msg, prog in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = msg
                }
            }
            self.largeFiles = files
            self.isLargeScanning = false
        }
    }
    
    public var filteredLargeFiles: [LargeFileItem] {
        if selectedLargeCategory == .all {
            return largeFiles
        }
        return largeFiles.filter { $0.category == selectedLargeCategory }
    }
    
    public func deleteSelectedLargeFiles() {
        Task {
            let (cleaned, _) = await largeFilesFinder.delete(items: largeFiles)
            self.largeFiles.removeAll { $0.isSelected }
            self.refreshSystemStats()
            self.toolkitAlertMessage = "Se eliminaron \(ByteCountFormatter.string(fromByteCount: cleaned, countStyle: .file)) de archivos grandes."
            self.showAlert = true
        }
    }
    
    // MARK: - Duplicate Files Actions
    public func startDuplicateScan() {
        guard !isDuplicateScanning else { return }
        isDuplicateScanning = true
        duplicateGroups = []
        
        Task {
            let groups = await duplicateFinder.scan { [weak self] msg, prog in
                Task { @MainActor [weak self] in
                    self?.junkProgressText = msg
                }
            }
            self.duplicateGroups = groups
            self.isDuplicateScanning = false
        }
    }
    
    public var totalDuplicateWastedSize: Int64 {
        duplicateGroups.reduce(0) { $0 + $1.totalWastedSize }
    }
    
    public func deleteDuplicates() {
        Task {
            let allItems = duplicateGroups.flatMap { $0.items }
            let (cleaned, _) = await duplicateFinder.delete(items: allItems)
            self.duplicateGroups.removeAll()
            self.refreshSystemStats()
            self.toolkitAlertMessage = "Se recuperaron \(ByteCountFormatter.string(fromByteCount: cleaned, countStyle: .file)) eliminando duplicados."
            self.showAlert = true
        }
    }
    
    // MARK: - Startup Items Actions
    public func loadStartupItems() {
        self.startupItems = startupManager.listStartupItems()
    }
    
    public func toggleStartupItem(_ item: StartupItem) {
        let newState = !item.isEnabled
        if startupManager.toggleItem(item, enable: newState) {
            loadStartupItems()
        }
    }
    
    // MARK: - Toolkit Actions
    public func freeUpRAM() {
        Task {
            let (_, msg) = await systemToolkit.freeUpMemory()
            self.refreshSystemStats()
            self.toolkitAlertMessage = msg
            self.showAlert = true
        }
    }
    
    public func flushDNS() {
        Task {
            let (_, msg) = await systemToolkit.flushDNSCache()
            self.toolkitAlertMessage = msg
            self.showAlert = true
        }
    }
}
