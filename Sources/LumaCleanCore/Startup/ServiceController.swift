import Foundation
import Darwin

public struct ServiceCommandResult {
    public let status: Int32
    public let output: String
    public init(status: Int32, output: String = "") { self.status = status; self.output = output }
}

public final class ServiceController {
    public typealias Runner = ([String]) throws -> ServiceCommandResult
    private let runner: Runner
    public init(runner: @escaping Runner = ServiceController.execute) { self.runner = runner }

    /// Salida en archivo temporal: evita bloqueos por llenar un pipe. Tiempo máximo acotado.
    public static func execute(_ arguments: [String]) throws -> ServiceCommandResult {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Luma-launchctl-" + UUID().uuidString)
        _ = FileManager.default.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        defer { try? FileManager.default.removeItem(at: url) }
        let output = try FileHandle(forWritingTo: url)
        defer { try? output.close() }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardOutput = output; process.standardError = output
        try process.run()
        let deadline = Date().addingTimeInterval(10)
        while process.isRunning && Date() < deadline { usleep(10_000) }
        if process.isRunning {
            process.terminate()
            usleep(50_000)
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
            throw FileOperationError.rejected("launchctl excedió el tiempo de espera")
        }
        process.waitUntilExit()
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        let data = try input.read(upToCount: 64 * 1024) ?? Data()
        return ServiceCommandResult(status: process.terminationStatus, output: String(decoding: data, as: UTF8.self))
    }
    public static func domain(_ type: LumaStartupType) -> String { type == .systemDaemon ? "system" : "gui/\(getuid())" }
    public func overrides(domain: String) throws -> [String: Bool] {
        let result = try checked(["print-disabled", domain])
        let pattern = #"^\s*"([^"]+)"\s*=>\s*(true|false|enabled|disabled)\s*[,;]?\s*$"#
        let regex = try NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
        let source = result.output as NSString
        var states: [String: Bool] = [:]
        for match in regex.matches(in: result.output, range: NSRange(location: 0, length: source.length)) {
            let value = source.substring(with: match.range(at: 2))
            states[source.substring(with: match.range(at: 1))] = value == "true" || value == "disabled"
        }
        return states
    }
    @discardableResult
    private func checked(_ args: [String]) throws -> ServiceCommandResult {
        let result = try runner(args)
        guard result.status == 0 else { throw FileOperationError.rejected("launchctl \(args.first ?? ""): código \(result.status). \(result.output.trimmingCharacters(in: .whitespacesAndNewlines))") }
        return result
    }
    private func loaded(_ target: String) throws -> Bool {
        let result = try runner(["print", target])
        if result.status == 0 { return true }
        if result.status == 113 { return false }
        throw FileOperationError.rejected("No se pudo comprobar el servicio: código \(result.status). \(result.output)")
    }
    public func validate(_ item: LumaStartupItem, settings: LumaCleanSettings) throws {
        guard !item.isProtected, !item.id.hasPrefix("com.apple."), item.itemType != .loginItem else { throw FileOperationError.rejected("Servicio protegido o gestionado por macOS") }
        guard item.itemType != .systemDaemon else { throw FileOperationError.rejected("Este servicio requiere la operación con autorización de administrador del gestor de inicio.") }
        try FileOperations.validateTree(item.plistURL, settings: settings)
        guard let snapshot = item.snapshot, try FileSnapshot.capture(item.plistURL) == snapshot else { throw FileOperationError.rejected("El plist cambió desde el escaneo. Recarga la lista.") }
        let data = try Data(contentsOf: item.plistURL)
        guard let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              plist["Label"] as? String == item.id, !item.id.contains("/"), !item.id.isEmpty else { throw FileOperationError.rejected("Label del servicio inválido o distinto del escaneado") }
    }
    public func setEnabled(_ item: LumaStartupItem, enabled: Bool, settings: LumaCleanSettings) -> (success: Bool, message: String) {
        do {
            try validate(item, settings: settings)
            if settings.dryRunMode { return (true, "Simulación: no se modificó el servicio") }
            let domain = Self.domain(item.itemType)
            let target = domain + "/" + item.id
            let data = try Data(contentsOf: item.plistURL)
            let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as! [String: Any]
            let oldDisabled = try overrides(domain: domain)[item.id] ?? (plist["Disabled"] as? Bool ?? false)
            let wasLoaded = try loaded(target)
            do {
                try checked([enabled ? "enable" : "disable", target])
                if enabled && !wasLoaded { try checked(["bootstrap", domain, item.plistURL.path]) }
                if !enabled && wasLoaded { try checked(["bootout", target]) }
                let states = try overrides(domain: domain)
                guard states[item.id] == !enabled else { throw FileOperationError.rejected("macOS no confirmó la política de inicio solicitada") }
                let isLoaded = try loaded(target)
                guard isLoaded == enabled else { throw FileOperationError.rejected("El estado cargado no coincide con la operación solicitada") }
            } catch {
                var recoveryErrors: [String] = []
                do { try checked([oldDisabled ? "disable" : "enable", target]) } catch { recoveryErrors.append(error.localizedDescription) }
                do {
                    let current = try loaded(target)
                    if wasLoaded && !current { try checked(["bootstrap", domain, item.plistURL.path]) }
                    if !wasLoaded && current { try checked(["bootout", target]) }
                } catch { recoveryErrors.append(error.localizedDescription) }
                throw FileOperationError.rejected(error.localizedDescription + (recoveryErrors.isEmpty ? " Se restauró el estado anterior." : " Restauración incompleta: " + recoveryErrors.joined(separator: "; ")))
            }
            AuditLogger.shared.log(module: "Inicio", filePath: item.plistURL.path, sizeBytes: 0, action: enabled ? "Enabled" : "Disabled", success: true)
            return (true, enabled ? "Servicio habilitado y cargado" : "Servicio deshabilitado y descargado")
        } catch {
            AuditLogger.shared.log(module: "Inicio", filePath: item.plistURL.path, sizeBytes: 0, action: "ServiceChangeFailed", success: false, message: error.localizedDescription)
            return (false, error.localizedDescription)
        }
    }
    /// Descarga sin cambiar la política persistente; se usa antes de retirar el plist.
    public func unload(_ item: LumaStartupItem, settings: LumaCleanSettings) throws {
        try validate(item, settings: settings)
        if settings.dryRunMode { return }
        let target = Self.domain(item.itemType) + "/" + item.id
        if try loaded(target) { try checked(["bootout", target]) }
        guard try !loaded(target) else { throw FileOperationError.rejected("El servicio sigue cargado") }
    }
}
