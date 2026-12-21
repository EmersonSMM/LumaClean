import Foundation
import IOKit
import Darwin

/// Representa una muestra puntual de métricas de hardware
public struct HardwareSample: Identifiable, Sendable {
    public let id = UUID()
    public let timestamp: Date
    public let cpuUsagePercent: Double
    public let cpuTemperatureCelsius: Double?
    public let thermalStateDescription: String
    public let fanSpeedRPM: Int?
    public let fanStatusText: String
    public let uploadSpeedBytesPerSec: UInt64
    public let downloadSpeedBytesPerSec: UInt64
    public let ramUsedBytes: UInt64
    public let ramTotalBytes: UInt64
    
    public var formattedUploadSpeed: String {
        let kb = Double(uploadSpeedBytesPerSec) / 1024.0
        if kb > 1024 {
            return String(format: "%.1f MB/s", kb / 1024.0)
        }
        return String(format: "%.1f KB/s", kb)
    }
    
    public var formattedDownloadSpeed: String {
        let kb = Double(downloadSpeedBytesPerSec) / 1024.0
        if kb > 1024 {
            return String(format: "%.1f MB/s", kb / 1024.0)
        }
        return String(format: "%.1f KB/s", kb)
    }
}

/// Motor de bajo nivel para métricas de CPU, Red, SMC y Sensores
public final class HardwareMetricsEngine {
    public static let shared = HardwareMetricsEngine()
    
    private var prevCPUTicks: (user: UInt32, sys: UInt32, idle: UInt32, nice: UInt32)?
    private var prevNetBytes: (inBytes: UInt64, outBytes: UInt64, time: Date)?
    
    // Buffer circular en memoria para métricas históricas (máx 60 muestras)
    private var historyBuffer: [HardwareSample] = []
    private let historyLock = NSLock()
    
    public init() {}
    
    // MARK: - CPU Usage
    
    public func getCPULoad() -> Double {
        var cpuLoad = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let kerr = withUnsafeMutablePointer(to: &cpuLoad) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        
        guard kerr == KERN_SUCCESS else { return 0.0 }
        
        let user = cpuLoad.cpu_ticks.0
        let sys = cpuLoad.cpu_ticks.1
        let idle = cpuLoad.cpu_ticks.2
        let nice = cpuLoad.cpu_ticks.3
        
        defer {
            prevCPUTicks = (user, sys, idle, nice)
        }
        
        guard let prev = prevCPUTicks else {
            return 5.0 // Valor estimado inicial mientras se recopila el segundo tick
        }
        
        let userDiff = Double(user >= prev.user ? user - prev.user : 0)
        let sysDiff = Double(sys >= prev.sys ? sys - prev.sys : 0)
        let idleDiff = Double(idle >= prev.idle ? idle - prev.idle : 0)
        let niceDiff = Double(nice >= prev.nice ? nice - prev.nice : 0)
        
        let total = userDiff + sysDiff + idleDiff + niceDiff
        if total > 0 {
            let active = userDiff + sysDiff + niceDiff
            return min(100.0, max(0.0, (active / total) * 100.0))
        }
        
        return 0.0
    }
    
    // MARK: - Network Throughput (getifaddrs)
    
    public func getNetworkSpeed() -> (uploadBytesPerSec: UInt64, downloadBytesPerSec: UInt64) {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else {
            return (0, 0)
        }
        defer { freeifaddrs(ifaddr) }
        
        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0
        
        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            if current.pointee.ifa_addr != nil && current.pointee.ifa_addr.pointee.sa_family == UInt8(AF_LINK) {
                if let data = current.pointee.ifa_data {
                    let ifData = data.assumingMemoryBound(to: if_data.self)
                    totalIn += UInt64(ifData.pointee.ifi_ibytes)
                    totalOut += UInt64(ifData.pointee.ifi_obytes)
                }
            }
            ptr = current.pointee.ifa_next
        }
        
        let now = Date()
        defer {
            prevNetBytes = (totalIn, totalOut, now)
        }
        
        guard let prev = prevNetBytes else {
            return (0, 0)
        }
        
        let elapsed = now.timeIntervalSince(prev.time)
        guard elapsed > 0.1 else { return (0, 0) }
        
        let inDiff = totalIn >= prev.inBytes ? totalIn - prev.inBytes : 0
        let outDiff = totalOut >= prev.outBytes ? totalOut - prev.outBytes : 0
        
        let inSpeed = UInt64(Double(inDiff) / elapsed)
        let outSpeed = UInt64(Double(outDiff) / elapsed)
        
        return (uploadBytesPerSec: outSpeed, downloadBytesPerSec: inSpeed)
    }
    
    // MARK: - Hardware Sensors (IOHID Thermal & SMC)
    
    // Declaraciones de API C no exportada de IOHID para lectura térmica en Apple Silicon
    private typealias IOHIDEventSystemClientRef = AnyObject
    private typealias IOHIDServiceClientRef = AnyObject
    private typealias IOHIDEventRef = AnyObject

    @_silgen_name("IOHIDEventSystemClientCreate")
    private static func hidCreate(_ allocator: CFAllocator?) -> AnyObject?

    @_silgen_name("IOHIDEventSystemClientSetMatching")
    private static func hidSetMatching(_ client: AnyObject, _ match: CFDictionary) -> Int32

    @_silgen_name("IOHIDEventSystemClientCopyServices")
    private static func hidCopyServices(_ client: AnyObject) -> CFArray?

    @_silgen_name("IOHIDServiceClientCopyEvent")
    private static func hidCopyEvent(_ service: AnyObject, _ type: Int64, _ options: Int32, _ timeout: Int64) -> AnyObject?

    @_silgen_name("IOHIDEventGetFloatValue")
    private static func hidGetFloat(_ event: AnyObject, _ field: UInt32) -> Double

    @_silgen_name("IOHIDServiceClientCopyProperty")
    private static func hidCopyProperty(_ service: AnyObject, _ property: CFString) -> AnyObject?

    private var cachedHIDClient: AnyObject?
    
    private func getOrCreateHIDClient() -> AnyObject? {
        if let existing = cachedHIDClient { return existing }
        guard let client = HardwareMetricsEngine.hidCreate(kCFAllocatorDefault) else { return nil }
        let dict: [String: Any] = [
            "PrimaryUsagePage": 0xff00,
            "PrimaryUsage": 5
        ]
        _ = HardwareMetricsEngine.hidSetMatching(client, dict as CFDictionary)
        self.cachedHIDClient = client
        return client
    }
    
    public func getHardwareSensors() -> (cpuTemperatureCelsius: Double?, thermalDescription: String, fanSpeedRPM: Int?, fanStatusText: String) {
        // 1. Estado térmico oficial del sistema operativo
        let thermalState = ProcessInfo.processInfo.thermalState
        let thermalDesc: String
        switch thermalState {
        case .nominal: thermalDesc = "Nominal"
        case .fair: thermalDesc = "Moderado"
        case .serious: thermalDesc = "Elevado"
        case .critical: thermalDesc = "Crítico"
        @unknown default: thermalDesc = "Normal"
        }
        
        // 2. Lectura real de temperatura de dies de CPU en Apple Silicon
        var detectedTemp: Double? = nil
        if let client = getOrCreateHIDClient(),
           let services = HardwareMetricsEngine.hidCopyServices(client) as? [AnyObject] {
            var temps: [Double] = []
            for service in services {
                let name = (HardwareMetricsEngine.hidCopyProperty(service, "Product" as CFString) as? String) ?? ""
                // Sensores de núcleos y clústeres de CPU (PMU tdie*)
                if name.contains("tdie") || name.contains("tdev") {
                    if let event = HardwareMetricsEngine.hidCopyEvent(service, 15, 0, 0) {
                        let temp = HardwareMetricsEngine.hidGetFloat(event, 15 << 16)
                        if temp > 15.0 && temp < 125.0 {
                            temps.append(temp)
                        }
                    }
                }
            }
            if !temps.isEmpty {
                let avg = temps.reduce(0.0, +) / Double(temps.count)
                detectedTemp = avg
            }
        }
        
        // 3. Detección honesta de ventilador por modelo de hardware
        var size: Int = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var modelChars = [CChar](repeating: 0, count: max(1, size))
        sysctlbyname("hw.model", &modelChars, &size, nil, 0)
        let model = String(cString: modelChars)
        
        let fanText: String
        if model.contains("MacBookAir") {
            fanText = "Sin ventilador"
        } else {
            #if arch(arm64)
            // En Apple Silicon con ventilación activa (Mac mini, MacBook Pro, Studio, Pro),
            // el firmware SMC gestiona los RPM dinámicamente y aísla la lectura directa a root.
            fanText = "Auto (Apple Silicon)"
            #else
            fanText = "Automático"
            #endif
        }
        
        return (detectedTemp, thermalDesc, nil, fanText)
    }
    
    // MARK: - Sample Aggregator & History Buffer
    
    public func recordSample() -> HardwareSample {
        let cpu = getCPULoad()
        let net = getNetworkSpeed()
        let sensors = getHardwareSensors()
        let mem = SystemMetrics.shared.getMemoryStats()
        
        let sample = HardwareSample(
            timestamp: Date(),
            cpuUsagePercent: cpu,
            cpuTemperatureCelsius: sensors.cpuTemperatureCelsius,
            thermalStateDescription: sensors.thermalDescription,
            fanSpeedRPM: sensors.fanSpeedRPM,
            fanStatusText: sensors.fanStatusText,
            uploadSpeedBytesPerSec: net.uploadBytesPerSec,
            downloadSpeedBytesPerSec: net.downloadBytesPerSec,
            ramUsedBytes: mem.usedBytes,
            ramTotalBytes: mem.totalBytes
        )
        
        historyLock.lock()
        historyBuffer.append(sample)
        if historyBuffer.count > 60 {
            historyBuffer.removeFirst(historyBuffer.count - 60)
        }
        historyLock.unlock()
        
        return sample
    }
    
    public func getHistory() -> [HardwareSample] {
        historyLock.lock()
        defer { historyLock.unlock() }
        return historyBuffer
    }
}
