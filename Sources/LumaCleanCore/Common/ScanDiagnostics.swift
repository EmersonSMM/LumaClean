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
        if Task.isCancelled { return 0 }
        let path = url.path
        var info = stat()
        guard lstat(path, &info) == 0 else {
            diagnostics.record(url, POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO), optional: optional)
            return 0
        }
        let context = ScanContext(diagnostics: diagnostics, settings: SettingsManager.shared.settings, rootDevice: nil)
        if context.isExcluded(path) { return 0 }
        switch info.st_mode & S_IFMT {
        case S_IFDIR:
            return context.directorySize(path)
        case S_IFREG:
            return Int64(info.st_blocks) * 512
        default:
            return 0
        }
    }
}
