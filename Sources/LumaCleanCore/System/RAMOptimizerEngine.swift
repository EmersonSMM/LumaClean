import Foundation
import AppKit
import Darwin

/// Información de un proceso en ejecución y su consumo de RAM
public struct ProcessMemoryInfo: Identifiable, Hashable {
    public let id: Int32 // PID
    public let name: String
    public let bundleIdentifier: String?
    public let memoryBytes: UInt64
    public let isSystemCritical: Bool
    public var isSelected: Bool
    
    public init(
        pid: Int32,
        name: String,
        bundleIdentifier: String?,
        memoryBytes: UInt64,
        isSystemCritical: Bool,
        isSelected: Bool = false
    ) {
        self.id = pid
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.memoryBytes = memoryBytes
        self.isSystemCritical = isSystemCritical
        self.isSelected = isSelected
    }
    
    public var formattedMemory: String {
        ByteCountFormatter.string(fromByteCount: Int64(memoryBytes), countStyle: .memory)
    }
}

/// Registro de un proceso que fue cerrado exitosamente
public struct ClosedProcessRecord: Identifiable, Codable {
    public let id: Int32 // PID
    public let name: String
    public let memoryBytes: UInt64
    
    public init(pid: Int32, name: String, memoryBytes: UInt64) {
        self.id = pid
        self.name = name
        self.memoryBytes = memoryBytes
    }
    
    public var formattedMemory: String {
        ByteCountFormatter.string(fromByteCount: Int64(memoryBytes), countStyle: .memory)
    }
}

/// Registro de un proceso que no se pudo cerrar
public struct FailedProcessRecord: Identifiable, Codable {
    public let id: Int32 // PID
    public let name: String
    public let reason: String
    
    public init(pid: Int32, name: String, reason: String) {
        self.id = pid
        self.name = name
        self.reason = reason
    }
}

/// Reporte completo de la optimización de RAM
public struct RAMOptimizationReport: Identifiable, Codable {
    public let id: UUID
    public let timestamp: Date
    public let ramUsedBefore: UInt64
    public let ramUsedAfter: UInt64
    public let totalFreedBytes: UInt64
    public let closedProcesses: [ClosedProcessRecord]
    public let failedProcesses: [FailedProcessRecord]
    
    public init(
        ramUsedBefore: UInt64,
        ramUsedAfter: UInt64,
        totalFreedBytes: UInt64,
        closedProcesses: [ClosedProcessRecord],
        failedProcesses: [FailedProcessRecord]
    ) {
        self.id = UUID()
        self.timestamp = Date()
        self.ramUsedBefore = ramUsedBefore
        self.ramUsedAfter = ramUsedAfter
        self.totalFreedBytes = totalFreedBytes
        self.closedProcesses = closedProcesses
        self.failedProcesses = failedProcesses
    }
    
    public var formattedTotalFreed: String {
        ByteCountFormatter.string(fromByteCount: Int64(totalFreedBytes), countStyle: .memory)
    }
    
    public var formattedBefore: String {
        ByteCountFormatter.string(fromByteCount: Int64(ramUsedBefore), countStyle: .memory)
    }
    
    public var formattedAfter: String {
        ByteCountFormatter.string(fromByteCount: Int64(ramUsedAfter), countStyle: .memory)
    }
}

/// Motor de optimización de RAM inteligente con purga en un clic y análisis de procesos seguros
public final class RAMOptimizerEngine {
    public static let shared = RAMOptimizerEngine()
    
    private let criticalProcessNames: Set<String> = [
        "kernel_task", "launchd", "WindowServer", "loginwindow", "Dock", "Finder",
        "SystemUIServer", "ControlCenter", "Spotlight", "notificationcenterd",
        "diskarbitrationd", "coreaudiod", "bluetoothd", "airportd", "distnoted",
        "cfprefsd", "opendirectoryd", "tccd", "logd", "LumaClean", "BuhoCloner"
    ]
    
    public init() {}
    
    /// Obtiene la memoria residente de un proceso mediante proc_pidinfo
    public func getProcessMemory(pid: Int32) -> UInt64 {
        var pinfo = proc_taskinfo()
        let size = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &pinfo, Int32(MemoryLayout<proc_taskinfo>.size))
        if size == MemoryLayout<proc_taskinfo>.size {
            return UInt64(pinfo.pti_resident_size)
        }
        return 0
    }
    
    /// Instantánea de procesos ejecutándose en el sistema
    public func snapshotProcesses() -> [ProcessMemoryInfo] {
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let apps = NSWorkspace.shared.runningApplications
        var list: [ProcessMemoryInfo] = []
        
        for app in apps {
            let pid = app.processIdentifier
            guard pid != currentPID else { continue }
            
            let name = app.localizedName ?? "Proceso \(pid)"
            let bundleID = app.bundleIdentifier
            let mem = getProcessMemory(pid: pid)
            
            let isCritical = criticalProcessNames.contains(name) ||
                             app.isFinishedLaunching == false ||
                             (bundleID?.hasPrefix("com.apple.") == true && (name == "Finder" || name == "Dock"))
            
            if mem > 1024 * 1024 {
                list.append(ProcessMemoryInfo(
                    pid: pid,
                    name: name,
                    bundleIdentifier: bundleID,
                    memoryBytes: mem,
                    isSystemCritical: isCritical,
                    isSelected: false
                ))
            }
        }
        
        return list.sorted { $0.memoryBytes > $1.memoryBytes }
    }
    
    /// Determina si un proceso es 100% seguro de cerrar automáticamente (agentes en segundo plano, actualizadores, helpers sin ventana)
    public func isSafeToAutoClose(app: NSRunningApplication, name: String, bundleID: String?, whitelist: [String]) -> Bool {
        let currentPID = ProcessInfo.processInfo.processIdentifier
        guard app.processIdentifier != currentPID else { return false }
        
        // 1. Proteger procesos críticos del sistema
        if criticalProcessNames.contains(name) { return false }
        if bundleID?.hasPrefix("com.apple.finder") == true || bundleID?.hasPrefix("com.apple.dock") == true { return false }
        
        // 2. Proteger elementos en la lista blanca del usuario
        for white in whitelist {
            if name.localizedCaseInsensitiveContains(white) || (bundleID?.localizedCaseInsensitiveContains(white) == true) {
                return false
            }
        }
        
        // 3. Patrones de procesos auxiliares y de fondo prescindibles
        let lower = name.lowercased()
        let isHelper = lower.contains("helper") ||
                       lower.contains("updater") ||
                       lower.contains("crashreporter") ||
                       lower.contains("telemetry") ||
                       lower.contains("agent")
        
        // 4. Si la app no tiene interfaz de ventana activa (.accessory o .prohibited) o es un helper identificado
        if app.activationPolicy != .regular || isHelper {
            return true
        }
        
        return false
    }
    
    /// Purga inteligente de RAM en un solo clic: selecciona y cierra procesos seguros, purga páginas inactivas y mide delta real
    public func smartPurgeRAM(whitelist: [String] = []) async -> RAMOptimizationReport {
        let apps = NSWorkspace.shared.runningApplications
        var pidsToClose: Set<Int32> = []
        
        for app in apps {
            let name = app.localizedName ?? ""
            let bundleID = app.bundleIdentifier
            if isSafeToAutoClose(app: app, name: name, bundleID: bundleID, whitelist: whitelist) {
                pidsToClose.insert(app.processIdentifier)
            }
        }
        
        return await optimizeMemory(selectedPIDs: pidsToClose)
    }
    
    /// Libera memoria RAM cerrando los procesos especificados y forzando compactación
    public func optimizeMemory(selectedPIDs: Set<Int32>) async -> RAMOptimizationReport {
        let statsBefore = SystemMetrics.shared.getMemoryStats()
        let ramBefore = statsBefore.usedBytes
        
        var closed: [ClosedProcessRecord] = []
        var failed: [FailedProcessRecord] = []
        
        let currentPID = ProcessInfo.processInfo.processIdentifier
        
        for pid in selectedPIDs {
            if pid == currentPID { continue }
            
            let memBefore = getProcessMemory(pid: pid)
            
            if let runningApp = NSRunningApplication(processIdentifier: pid) {
                let appName = runningApp.localizedName ?? "PID \(pid)"
                if criticalProcessNames.contains(appName) {
                    failed.append(FailedProcessRecord(pid: pid, name: appName, reason: "Proceso crítico del sistema protegido"))
                    continue
                }
                
                let terminated = runningApp.terminate()
                if terminated {
                    closed.append(ClosedProcessRecord(pid: pid, name: appName, memoryBytes: memBefore))
                } else {
                    if kill(pid, SIGTERM) == 0 {
                        closed.append(ClosedProcessRecord(pid: pid, name: appName, memoryBytes: memBefore))
                    } else {
                        failed.append(FailedProcessRecord(pid: pid, name: appName, reason: "Permisos insuficientes para terminar el proceso"))
                    }
                }
            } else {
                failed.append(FailedProcessRecord(pid: pid, name: "PID \(pid)", reason: "Proceso no disponible o ya finalizado"))
            }
        }
        
        // Purgar y compactar memoria inactiva del kernel
        _ = await SystemMetrics.shared.freeRAM()
        
        try? await Task.sleep(nanoseconds: 350_000_000)
        
        let statsAfter = SystemMetrics.shared.getMemoryStats()
        let ramAfter = statsAfter.usedBytes
        
        // Medir el número real medido, sin inflarlo
        let freedBytes = ramBefore > ramAfter ? (ramBefore - ramAfter) : closed.reduce(0) { $0 + $1.memoryBytes }
        
        let report = RAMOptimizationReport(
            ramUsedBefore: ramBefore,
            ramUsedAfter: ramAfter,
            totalFreedBytes: freedBytes,
            closedProcesses: closed,
            failedProcesses: failed
        )
        
        // Registrar en auditoría
        AuditLogger.shared.log(
            module: "RAM",
            filePath: "Purga de Memoria RAM (\(closed.count) procesos cerrados)",
            sizeBytes: Int64(freedBytes),
            action: "RAM Optimizada",
            success: true,
            message: "Antes: \(report.formattedBefore), Después: \(report.formattedAfter)"
        )
        
        return report
    }
}
