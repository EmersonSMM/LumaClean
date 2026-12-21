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
    
    public let simulated: Bool

    public init(
        ramUsedBefore: UInt64,
        ramUsedAfter: UInt64,
        totalFreedBytes: UInt64,
        closedProcesses: [ClosedProcessRecord],
        failedProcesses: [FailedProcessRecord],
        simulated: Bool = false
    ) {
        self.simulated = simulated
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
    
    /// Se comparan identificadores, no nombres: el nombre visible cambia con el idioma.
    private static let protectedBundleIDs: Set<String> = [
        "com.apple.finder", "com.apple.dock", "com.apple.loginwindow", "com.apple.systemuiserver",
        "com.antigravity.LumaClean"
    ]

    /// Solo aplicaciones normales, con icono en el Dock, que el usuario puede reconocer.
    /// Agentes, helpers y utilidades de barra de menús nunca se ofrecen.
    public static func isClosable(bundleID: String?, activationPolicy: NSApplication.ActivationPolicy) -> Bool {
        guard activationPolicy == .regular, let bundleID else { return false }
        return !protectedBundleIDs.contains(bundleID)
    }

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
    
    /// Aplicaciones abiertas que el usuario puede elegir cerrar. Ninguna viene marcada.
    public func snapshotProcesses(whitelist: [String] = []) -> [ProcessMemoryInfo] {
        let currentPID = ProcessInfo.processInfo.processIdentifier
        var list: [ProcessMemoryInfo] = []

        for app in NSWorkspace.shared.runningApplications {
            let pid = app.processIdentifier
            let bundleID = app.bundleIdentifier
            guard pid != currentPID, Self.isClosable(bundleID: bundleID, activationPolicy: app.activationPolicy) else { continue }
            let name = app.localizedName ?? "Proceso \(pid)"
            guard !whitelist.contains(where: { !$0.isEmpty && (name.localizedCaseInsensitiveContains($0) || bundleID?.localizedCaseInsensitiveContains($0) == true) }) else { continue }
            list.append(ProcessMemoryInfo(pid: pid, name: name, bundleIdentifier: bundleID,
                                          memoryBytes: getProcessMemory(pid: pid), isSystemCritical: false))
        }

        return list.sorted { $0.memoryBytes > $1.memoryBytes }
    }

    /// Pide a las apps elegidas que se cierren. Nunca fuerza: si piden guardar cambios, siguen abiertas.
    public func optimizeMemory(selectedPIDs: Set<Int32>, dryRun: Bool) async -> RAMOptimizationReport {
        let ramBefore = SystemMetrics.shared.getMemoryStats().usedBytes

        var closed: [ClosedProcessRecord] = []
        var failed: [FailedProcessRecord] = []
        var pending: [(app: NSRunningApplication, record: ClosedProcessRecord)] = []

        for pid in selectedPIDs.sorted() {
            guard pid != ProcessInfo.processInfo.processIdentifier,
                  let app = NSRunningApplication(processIdentifier: pid),
                  Self.isClosable(bundleID: app.bundleIdentifier, activationPolicy: app.activationPolicy) else {
                failed.append(FailedProcessRecord(pid: pid, name: "PID \(pid)", reason: "Proceso no disponible o protegido"))
                continue
            }
            let name = app.localizedName ?? "PID \(pid)"
            let record = ClosedProcessRecord(pid: pid, name: name, memoryBytes: getProcessMemory(pid: pid))
            if dryRun {
                closed.append(record)
            } else if app.terminate() {
                pending.append((app, record))
            } else {
                failed.append(FailedProcessRecord(pid: pid, name: name, reason: "La app rechazó la petición de cierre"))
            }
        }

        if !dryRun {
            // La señal 0 solo consulta si el proceso sigue existiendo.
            for _ in 0..<20 where pending.contains(where: { kill($0.record.id, 0) == 0 && !$0.app.isTerminated }) {
                try? await Task.sleep(nanoseconds: 150_000_000)
            }
            for item in pending {
                if item.app.isTerminated || kill(item.record.id, 0) != 0 { closed.append(item.record) }
                else { failed.append(FailedProcessRecord(pid: item.record.id, name: item.record.name, reason: "Sigue abierta; puede estar pidiendo guardar cambios")) }
            }
try? await Task.sleep(nanoseconds: 350_000_000)
        }

        let ramAfter = dryRun ? ramBefore : SystemMetrics.shared.getMemoryStats().usedBytes
        // Solo la diferencia medida; nunca se suma la memoria de lo cerrado.
        let freedBytes = ramBefore > ramAfter ? ramBefore - ramAfter : 0

        let report = RAMOptimizationReport(
            ramUsedBefore: ramBefore,
            ramUsedAfter: ramAfter,
            totalFreedBytes: freedBytes,
            closedProcesses: closed,
            failedProcesses: failed,
            simulated: dryRun
        )

        // Registrar en auditoría
        AuditLogger.shared.log(
            module: "RAM",
            filePath: "Purga de Memoria RAM (\(closed.count) apps\(dryRun ? ", simulación" : " cerradas"))",
            sizeBytes: Int64(freedBytes),
            action: dryRun ? "SimulatedDryRun" : "RAM Optimizada",
            success: true,
            message: "Antes: \(report.formattedBefore), Después: \(report.formattedAfter)"
        )
        
        return report
    }
}
