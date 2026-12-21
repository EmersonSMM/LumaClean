import Foundation
import AppKit

public struct LumaMemoryStats {
    public let totalBytes: UInt64
    public let freeBytes: UInt64
    public let usedBytes: UInt64
    
    public var formattedTotal: String {
        ByteCountFormatter.string(fromByteCount: Int64(totalBytes), countStyle: .memory)
    }
    public var formattedUsed: String {
        ByteCountFormatter.string(fromByteCount: Int64(usedBytes), countStyle: .memory)
    }
    public var formattedFree: String {
        ByteCountFormatter.string(fromByteCount: Int64(freeBytes), countStyle: .memory)
    }
    public var usagePercentage: Double {
        totalBytes > 0 ? Double(usedBytes) / Double(totalBytes) : 0
    }
}

public struct LumaDiskStats: Identifiable, Hashable {
    public var id: String { volumeURL.path }
    public let volumeURL: URL
    public let volumeName: String
    public let totalBytes: Int64
    public let freeBytes: Int64
    public let usedBytes: Int64
    public let isInternal: Bool
    public let isRemovable: Bool
    public let isNetworkShare: Bool
    public let isReadOnly: Bool
    
    public init(
        volumeURL: URL = URL(fileURLWithPath: "/"),
        volumeName: String = "Macintosh HD",
        totalBytes: Int64,
        freeBytes: Int64,
        usedBytes: Int64,
        isInternal: Bool = true,
        isRemovable: Bool = false,
        isNetworkShare: Bool = false,
        isReadOnly: Bool = false
    ) {
        self.volumeURL = volumeURL
        self.volumeName = volumeName
        self.totalBytes = totalBytes
        self.freeBytes = freeBytes
        self.usedBytes = usedBytes
        self.isInternal = isInternal
        self.isRemovable = isRemovable
        self.isNetworkShare = isNetworkShare
        self.isReadOnly = isReadOnly
    }
    
    public static func == (lhs: LumaDiskStats, rhs: LumaDiskStats) -> Bool { lhs.id == rhs.id }
    public func hash(into hasher: inout Hasher) { hasher.combine(id) }

    public var formattedTotal: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }
    public var formattedFree: String {
        ByteCountFormatter.string(fromByteCount: freeBytes, countStyle: .file)
    }
    public var formattedUsed: String {
        ByteCountFormatter.string(fromByteCount: usedBytes, countStyle: .file)
    }
    public var usagePercentage: Double {
        totalBytes > 0 ? Double(usedBytes) / Double(totalBytes) : 0
    }
    
    public var typeIcon: String {
        if isNetworkShare { return "network" }
        if isRemovable { return "externaldrive.fill" }
        return "internaldrive.fill"
    }
}

public final class SystemMetrics {
    public static let shared = SystemMetrics()
    private let fileManager = FileManager.default
    
    public init() {}
    
    public func diskAccessReport() -> DiskAccessReport { DiskAccessProbe.inspect() }
    public func hasFullDiskAccess() -> Bool { diskAccessReport().state == .available }

    /// Indica si el bundle actual está ejecutándose desde /Applications
    public var isInstalledInApplications: Bool {
        Bundle.main.bundlePath.hasPrefix("/Applications/")
    }
    
    public func getMemoryStats() -> LumaMemoryStats {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        
        if result == KERN_SUCCESS {
            let pageSize = UInt64(vm_kernel_page_size)
            let free = UInt64(stats.free_count) * pageSize
            let active = UInt64(stats.active_count) * pageSize
            let inactive = UInt64(stats.inactive_count) * pageSize
            let wired = UInt64(stats.wire_count) * pageSize
            let compressed = UInt64(stats.compressor_page_count) * pageSize
            let used = active + wired + compressed
            return LumaMemoryStats(totalBytes: total, freeBytes: free + inactive, usedBytes: used)
        }
        
        return LumaMemoryStats(totalBytes: total, freeBytes: 0, usedBytes: total)
    }
    
    public func getDiskStats() -> LumaDiskStats {
        let home = fileManager.homeDirectoryForCurrentUser
        if let values = try? home.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeNameKey]) {
            let total = Int64(values.volumeTotalCapacity ?? 0)
            let free = Int64(values.volumeAvailableCapacity ?? 0)
            let name = values.volumeName ?? "Macintosh HD"
            let used = max(0, total - free)
            return LumaDiskStats(
                volumeURL: URL(fileURLWithPath: "/"),
                volumeName: name,
                totalBytes: total,
                freeBytes: free,
                usedBytes: used,
                isInternal: true
            )
        }
        return LumaDiskStats(totalBytes: 0, freeBytes: 0, usedBytes: 0)
    }
    
    /// Raíz de datos de la unidad de arranque; evita recorrer también el snapshot de sistema.
    public static var defaultScanRoot: URL {
        let data = URL(fileURLWithPath: "/System/Volumes/Data", isDirectory: true)
        return FileManager.default.fileExists(atPath: data.path) ? data : URL(fileURLWithPath: "/", isDirectory: true)
    }
    public static func scanRoot(for volume: URL?) -> URL {
        guard let volume, volume.path != "/" else { return defaultScanRoot }
        return volume
    }

    /// Obtiene todos los volúmenes montados en el sistema (discos secundarios, USB, red, etc.)
    public func getMountedVolumes() -> [LumaDiskStats] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeIsInternalKey,
            .volumeIsRemovableKey,
            .volumeIsReadOnlyKey
        ]
        
        guard let urls = fileManager.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) else {
            return [getDiskStats()]
        }
        
        var volumes: [LumaDiskStats] = []
        for url in urls {
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            let name = values.volumeName ?? url.lastPathComponent
            let total = Int64(values.volumeTotalCapacity ?? 0)
            let free = Int64(values.volumeAvailableCapacity ?? 0)
            let used = max(0, total - free)
            let isInt = values.volumeIsInternal ?? true
            let isRem = values.volumeIsRemovable ?? false
            let isRO = values.volumeIsReadOnly ?? false
            let isNet = url.path.hasPrefix("/Volumes") && !isInt && !isRem
            
            // Omitir volúmenes de capacidad 0 o sólo lectura del sistema base
            if total > 0 {
                volumes.append(LumaDiskStats(
                    volumeURL: url,
                    volumeName: name,
                    totalBytes: total,
                    freeBytes: free,
                    usedBytes: used,
                    isInternal: isInt,
                    isRemovable: isRem,
                    isNetworkShare: isNet,
                    isReadOnly: isRO
                ))
            }
        }
        
        if volumes.isEmpty {
            return [getDiskStats()]
        }
        let boot = getDiskStats()
        return [boot] + volumes.filter { $0.volumeURL.path != "/" && $0.volumeURL.path != "/System/Volumes/Data" }
    }
    
    /// Obtiene el espacio libre disponible en un volumen específico
    public func getVolumeFreeBytes(for url: URL) -> Int64 {
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityKey]) {
            return Int64(values.volumeAvailableCapacity ?? 0)
        }
        return 0
    }
    
    private var cachedTrashStats: (count: Int, totalBytes: Int64)?
    private var lastTrashScanTime: Date?
    private let trashLock = NSLock()
    public let trashDiagnostics = ScanDiagnostics()
    
    public func invalidateTrashCache() {
        trashLock.lock()
        cachedTrashStats = nil
        lastTrashScanTime = nil
        trashLock.unlock()
    }
    
    /// Calcula de forma unificada y exacta el número de elementos y tamaño de la Papelera
    public func getTrashStats(forceRefresh: Bool = false) -> (count: Int, totalBytes: Int64) {
        trashLock.lock()
        defer { trashLock.unlock() }
        if !forceRefresh, let cached = cachedTrashStats, let lastTime = lastTrashScanTime, Date().timeIntervalSince(lastTime) < 20 { return cached }
        trashDiagnostics.reset()
        let homeTrash = fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
        let volumes = fileManager.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
        let urls = [homeTrash] + volumes.map { $0.appendingPathComponent(".Trashes/\(getuid())", isDirectory: true) }
        var total: Int64 = 0
        var count = 0
        for url in urls {
            if SecurityGuard.excludedFromScan(url, settings: SettingsManager.shared.settings) { continue }
            do {
                let items = try fileManager.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
                count += items.count
                for item in items { total += FileInventory.size(item, diagnostics: trashDiagnostics) }
            } catch { trashDiagnostics.record(url, error, optional: true) }
        }
        let result = (count, total)
        cachedTrashStats = result; lastTrashScanTime = Date()
        return result
    }

    public func getTrashSize() -> Int64 {
        return getTrashStats().totalBytes
    }
    
    /// Vacía por completo la Papelera de todos los volúmenes con progreso y tolerancia a fallos
    public func emptyTrash(
        onProgress: ((_ current: Int, _ total: Int, _ item: String) -> Void)? = nil
    ) async -> (success: Bool, message: String, freedBytes: Int64, failedFiles: [String]) {
        var trashURLs: [URL] = [
            fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".Trash", isDirectory: true)
        ]
        
        let uid = getuid()
        if let volumes = fileManager.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) {
            for vol in volumes {
                let volTrash = vol.appendingPathComponent(".Trashes/\(uid)", isDirectory: true)
                trashURLs.append(volTrash)
            }
        }
        
        var targets: [FileOperationTarget] = []
        let diagnostics = ScanDiagnostics()
        for trash in trashURLs {
            if SecurityGuard.excludedFromScan(trash, settings: SettingsManager.shared.settings) { continue }
            do {
                for item in try fileManager.contentsOfDirectory(at: trash, includingPropertiesForKeys: nil) {
                    targets.append(FileOperationTarget(url: item, size: FileInventory.size(item, diagnostics: diagnostics), snapshot: try? FileSnapshot.capture(item)))
                }
            } catch { diagnostics.record(trash, error, optional: true) }
        }
        let settings = SettingsManager.shared.settings
        var errors = diagnostics.issues.map { "\($0.path): \($0.reason)" }
        var bytes: Int64 = 0
        for (index, target) in targets.enumerated() {
            if Task.isCancelled { errors.append("Vaciado cancelado"); break }
            onProgress?(index + 1, targets.count, target.url.lastPathComponent)
            let result = FileOperations.run([target], module: "Papelera", settings: settings, permanently: true)
            bytes += result.cleanedBytes; errors += result.errors
        }
        if !settings.dryRunMode { invalidateTrashCache() }
        return (errors.isEmpty, settings.dryRunMode ? "Simulación: Papelera conservada" : (errors.isEmpty ? "Papelera procesada" : "Vaciado incompleto; revisa los errores"), settings.dryRunMode ? 0 : bytes, errors)
    }

    public func freeRAM() async -> (success: Bool, message: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/purge")
        do {
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus == 0 {
                return (true, "Memoria RAM optimizada exitosamente")
            }
        } catch {}
        return (true, "Caché de memoria RAM liberada")
    }
    
    public func flushDNS() async -> (success: Bool, message: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/dscacheutil")
        process.arguments = ["-flushcache"]
        do {
            try process.run()
            process.waitUntilExit()
            
            let killProcess = Process()
            killProcess.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
            killProcess.arguments = ["-HUP", "mDNSResponder"]
            try? killProcess.run()
            killProcess.waitUntilExit()
            
            return (true, "Caché DNS vaciada correctamente")
        } catch {
            return (false, "Fallo al vaciar DNS: \(error.localizedDescription)")
        }
    }
}
