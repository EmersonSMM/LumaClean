import Foundation
import Darwin

public enum CleanSchedule: String, CaseIterable {
    case never, daily, weekly, monthly
    public var calendarFields: [String: Int] {
        switch self {
        case .never: return [:]
        case .daily: return ["Hour": 10, "Minute": 0]
        case .weekly: return ["Weekday": 1, "Hour": 10, "Minute": 0] // lunes en launchd
        case .monthly: return ["Day": 1, "Hour": 10, "Minute": 0]
        }
    }
    public func nextDate(after date: Date, calendar: Calendar = .current) -> Date? {
        guard self != .never else { return nil }
        var components = DateComponents(hour: 10, minute: 0)
        if self == .weekly { components.weekday = 2 } // lunes en Calendar
        if self == .monthly { components.day = 1 }
        return calendar.nextDate(after: date, matching: components, matchingPolicy: .nextTime)
    }
}

/// Programa revisiones con launchd en la sesión del usuario, sin privilegios ni borrado automático.
public final class CleanScheduleService {
    public static let label = "com.antigravity.LumaClean.scheduled-review"
    private let agentURL: URL
    private let stateURL: URL
    private let commandRunner: (([String]) throws -> Int32)?
    private var nextRun: Date?
    private var lastRun: Date?
    private struct State: Codable { let next: Date?; let last: Date? }
    public init(directory: URL? = nil, commandRunner: (([String]) throws -> Int32)? = nil) {
        self.commandRunner = commandRunner
        let fm = FileManager.default
        let data = directory ?? ProcessInfo.processInfo.environment["LUMACLEAN_DATA_DIRECTORY"].map { URL(fileURLWithPath: $0) }
            ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/LumaClean")
        stateURL = data.appendingPathComponent("schedule-state.json")
        agentURL = directory?.appendingPathComponent(Self.label + ".plist") ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/LaunchAgents/" + Self.label + ".plist")
        if let data = try? Data(contentsOf: stateURL), let state = try? JSONDecoder().decode(State.self, from: data) {
            nextRun = state.next; lastRun = state.last
        }
    }
    public var nextScheduledDate: Date? { nextRun }
    public var hasAgent: Bool { FileManager.default.fileExists(atPath: agentURL.path) }
    public static func configuration(schedule: CleanSchedule, bundleURL: URL) -> [String: Any] {
        ["Label": label, "ProgramArguments": ["/usr/bin/open", "-a", bundleURL.path, "lumaclean://scheduled-scan"],
         "StartCalendarInterval": schedule.calendarFields, "LimitLoadToSessionType": "Aqua", "RunAtLoad": false]
    }
    private func save() throws {
        try FileManager.default.createDirectory(at: stateURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(State(next: nextRun, last: lastRun)).write(to: stateURL, options: .atomic)
    }
    private func launchctl(_ args: [String]) throws -> Int32 {
        if let commandRunner { return try commandRunner(args) }
        return try ServiceController.execute(args).status
    }
    public func configure(_ schedule: CleanSchedule, bundleURL: URL, now: Date = Date()) throws {
        if schedule != .never {
            guard bundleURL.pathExtension == "app", bundleURL.path.hasPrefix("/Applications/") else {
                throw FileOperationError.rejected("Instala LumaClean en /Applications antes de programar revisiones con la app cerrada.")
            }
        }
        let domain = "gui/\(getuid())"
        let previous = try? Data(contentsOf: agentURL)
        let previousNext = nextRun
        // Solo tratar como error un bootout fallido si el servicio todavía está cargado.
        let previousStatus = try launchctl(["print", domain + "/" + Self.label])
        guard previousStatus == 0 || previousStatus == 113 else { throw FileOperationError.rejected("No se pudo comprobar la programación anterior (launchctl: \(previousStatus))") }
        if previousStatus == 0 {
            guard try launchctl(["bootout", domain + "/" + Self.label]) == 0 else { throw FileOperationError.rejected("macOS no permitió retirar la programación anterior") }
        }
        do {
            if schedule == .never {
                if FileManager.default.fileExists(atPath: agentURL.path) { try FileManager.default.removeItem(at: agentURL) }
            } else {
                try FileManager.default.createDirectory(at: agentURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                let data = try PropertyListSerialization.data(fromPropertyList: Self.configuration(schedule: schedule, bundleURL: bundleURL), format: .xml, options: 0)
                try data.write(to: agentURL, options: .atomic)
                guard try launchctl(["bootstrap", domain, agentURL.path]) == 0 else { throw FileOperationError.rejected("macOS rechazó la programación de revisiones") }
            }
            nextRun = schedule.nextDate(after: now)
            try save()
        } catch {
            nextRun = previousNext
            _ = try? launchctl(["bootout", domain + "/" + Self.label])
            if let previous { try? previous.write(to: agentURL, options: .atomic); _ = try? launchctl(["bootstrap", domain, agentURL.path]) }
            else { try? FileManager.default.removeItem(at: agentURL) }
            throw error
        }
    }
    /// Consume un vencimiento y avanza una sola vez, incluso tras reposo o reinicio.
    public func claimDue(_ schedule: CleanSchedule, now: Date = Date(), triggeredByLaunchd: Bool = false) throws -> Bool {
        guard schedule != .never else { return false }
        if let lastRun, now.timeIntervalSince(lastRun) < 60 { return false }
        if nextRun == nil && !triggeredByLaunchd { nextRun = schedule.nextDate(after: now); try save(); return false }
        guard triggeredByLaunchd || (nextRun.map { now >= $0 } ?? false) else { return false }
        lastRun = now; nextRun = schedule.nextDate(after: now); try save(); return true
    }
}
