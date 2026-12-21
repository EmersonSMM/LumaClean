import Foundation

public struct DiskAccessCheck: Identifiable {
    public var id: String { path }
    public let path: String
    public let result: String
    public let readable: Bool
    public let missing: Bool
    public let isDirectory: Bool
    public init(path: String, result: String, readable: Bool, missing: Bool = false, isDirectory: Bool) {
        self.path = path; self.result = result; self.readable = readable; self.missing = missing; self.isDirectory = isDirectory
    }
}

public struct DiskAccessReport {
    public enum State { case available, partial, unknown }
    public let checks: [DiskAccessCheck]
    public var state: State {
        let directories = checks.filter { $0.isDirectory && !$0.missing }
        if directories.contains(where: { !$0.readable }) { return .partial }
        if checks.contains(where: { !$0.isDirectory && $0.readable }) || directories.filter({ $0.readable }).count >= 2 { return .available }
        return .unknown
    }
    public var summary: String {
        switch state {
        case .available: return "Lectura disponible en las rutas protegidas comprobadas. macOS decide el acceso a cada carpeta; esto no concede escritura ni evita SIP."
        case .partial: return "Hay rutas protegidas sin acceso. Si el permiso ya está activo, comprueba la copia de la app y ciérrala por completo antes de volver a abrirla."
        case .unknown: return "No se pudo determinar el acceso con estas pruebas. Un archivo de comprobación ausente no significa permiso denegado."
        }
    }
    public var details: String { checks.map { "\($0.path): \($0.result)" }.joined(separator: "\n") }
}

/// Pruebas de lectura, no consulta del estado privado de TCC. Nunca lee el contenido de las bases.
public enum DiskAccessProbe {
    public static func inspect(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                               read: ((URL, Bool) throws -> Void)? = nil) -> DiskAccessReport {
        let targets: [(URL, Bool)] = [
            (URL(fileURLWithPath: "/Library/Application Support/com.apple.TCC/TCC.db"), false),
            (home.appendingPathComponent("Library/Application Support/com.apple.TCC/TCC.db"), false),
            (home.appendingPathComponent("Library/Mail"), true),
            (home.appendingPathComponent("Library/Safari"), true),
            (home.appendingPathComponent(".Trash"), true)
        ]
        let reader: (URL, Bool) throws -> Void = read ?? { url, directory in
            if directory { _ = try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) }
            else { let handle = try FileHandle(forReadingFrom: url); try handle.close() }
        }
        let checks = targets.map { url, directory -> DiskAccessCheck in
            do { try reader(url, directory); return DiskAccessCheck(path: url.path, result: "Lectura disponible", readable: true, isDirectory: directory) }
            catch {
                let ns = error as NSError
                let missing = (ns.domain == NSCocoaErrorDomain && [4, 260].contains(ns.code)) || (ns.domain == NSPOSIXErrorDomain && ns.code == 2)
                return DiskAccessCheck(path: url.path, result: missing ? "No existe; no indica denegación" : "No accesible: \(ns.localizedDescription) (\(ns.domain):\(ns.code))", readable: false, missing: missing, isDirectory: directory)
            }
        }
        return DiskAccessReport(checks: checks)
    }
}
