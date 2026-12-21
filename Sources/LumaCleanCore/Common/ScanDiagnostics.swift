import Foundation

public struct ScanIssue: Identifiable, Hashable {
    public var id: String { path + reason }
    public let path: String
    public let reason: String
    public let accessDenied: Bool
    public init(path: String, error: Error) {
        self.path = path
        let ns = error as NSError
        let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError
        accessDenied = (ns.domain == NSCocoaErrorDomain && [257, 513].contains(ns.code)) ||
            (ns.domain == NSPOSIXErrorDomain && [1, 13].contains(ns.code)) ||
            (underlying?.domain == NSPOSIXErrorDomain && [1, 13].contains(underlying?.code ?? 0))
        reason = accessDenied ? "Acceso denegado. Revisa Archivos y carpetas o Acceso total al disco en Ajustes. Los permisos de escritura pueden requerir administrador." : ns.localizedDescription
    }
}

public final class ScanDiagnostics: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [ScanIssue] = []
    public init() {}
    public var issues: [ScanIssue] { lock.lock(); defer { lock.unlock() }; return storage }
    public func reset() { lock.lock(); storage = []; lock.unlock() }
    public func record(_ url: URL, _ error: Error, optional: Bool = false) {
        let ns = error as NSError
        if optional && ((ns.domain == NSCocoaErrorDomain && [4, 260].contains(ns.code)) || (ns.domain == NSPOSIXErrorDomain && ns.code == 2)) { return }
        let issue = ScanIssue(path: url.path, error: error)
        lock.lock(); defer { lock.unlock() }
        if !storage.contains(issue) { storage.append(issue) }
    }
}

public enum FileInventory {
    /// Tamaño asignado de archivos regulares, sin seguir symlinks ni duplicar hardlinks.
    public static func size(_ url: URL, diagnostics: ScanDiagnostics, optional: Bool = false) -> Int64 {
        var identities = Set<String>()
        return measure(url, diagnostics: diagnostics, optional: optional, identities: &identities)
    }
    private static func measure(_ url: URL, diagnostics: ScanDiagnostics, optional: Bool, identities: inout Set<String>) -> Int64 {
        if Task.isCancelled || SecurityGuard.excludedFromScan(url, settings: SettingsManager.shared.settings) { return 0 }
        do {
            let values = try url.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .isRegularFileKey, .fileAllocatedSizeKey, .fileSizeKey])
            if values.isSymbolicLink == true { return 0 }
            if values.isDirectory == true {
                return try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil).reduce(0) {
                    $0 + measure($1, diagnostics: diagnostics, optional: false, identities: &identities)
                }
            }
            guard values.isRegularFile == true else { return 0 }
            let snapshot = try FileSnapshot.capture(url)
            guard identities.insert("\(snapshot.device):\(snapshot.inode)").inserted else { return 0 }
            return Int64(values.fileAllocatedSize ?? values.fileSize ?? 0)
        } catch { diagnostics.record(url, error, optional: optional); return 0 }
    }
}
