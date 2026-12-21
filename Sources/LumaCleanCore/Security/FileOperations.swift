import Foundation
import Darwin

public struct FileSnapshot: Equatable, Hashable {
    public let device: Int32
    public let inode: UInt64
    public let size: Int64
    public let modifiedSeconds: Int64
    public let modifiedNanos: Int64
    public let changedSeconds: Int64
    public let changedNanos: Int64

    public static func capture(_ url: URL) throws -> FileSnapshot {
        var info = stat()
        guard lstat(url.path, &info) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        guard info.st_mode & S_IFMT != S_IFLNK else { throw FileOperationError.rejected("No se operan enlaces simbólicos: \(url.path)") }
        return FileSnapshot(device: info.st_dev, inode: info.st_ino, size: info.st_size,
                            modifiedSeconds: Int64(info.st_mtimespec.tv_sec), modifiedNanos: Int64(info.st_mtimespec.tv_nsec),
                            changedSeconds: Int64(info.st_ctimespec.tv_sec), changedNanos: Int64(info.st_ctimespec.tv_nsec))
    }
}

public enum FileOperationError: LocalizedError {
    case rejected(String)
    public var errorDescription: String? { if case .rejected(let message) = self { return message }; return nil }
}

public struct FileOperationTarget {
    public let url: URL
    public let size: Int64
    public let snapshot: FileSnapshot?
    public init(url: URL, size: Int64, snapshot: FileSnapshot?) {
        self.url = url; self.size = size; self.snapshot = snapshot
    }
}

public struct FileOperationActions {
    public let trash: (URL) throws -> Void
    public let delete: (URL) throws -> Void
    public init(trash: @escaping (URL) throws -> Void, delete: @escaping (URL) throws -> Void) {
        self.trash = trash; self.delete = delete
    }
    public static var system: FileOperationActions {
        FileOperationActions(trash: { url in
            var result: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &result)
        }, delete: { try FileManager.default.removeItem(at: $0) })
    }
}

/// Política común. No desbloquea archivos ni eleva privilegios. La simulación solo escribe auditoría.
public enum FileOperations {
    public static func nonOverlapping<T>(_ items: [T], url: (T) -> URL) -> [T] {
        var paths: [String] = []
        return items.sorted { url($0).pathComponents.count < url($1).pathComponents.count }.filter {
            let path = SecurityGuard.canonicalPath(url($0))
            guard !paths.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) else { return false }
            paths.append(path); return true
        }
    }

    public static func validateTree(_ url: URL, settings: LumaCleanSettings) throws {
        let check = SecurityGuard.validate(url: url, whitelist: settings.whitelist + settings.excludedVolumes)
        guard check.isSafe else { throw FileOperationError.rejected(check.reason ?? "Ruta protegida") }
        _ = try FileSnapshot.capture(url)
        let values = try url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isSymbolicLink != true else { throw FileOperationError.rejected("Enlace simbólico omitido") }
        if values.isDirectory == true {
            // Revisar nombres excluidos también dentro de una carpeta seleccionada.
            for child in try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil) {
                let check = SecurityGuard.validate(url: child, whitelist: settings.whitelist + settings.excludedVolumes)
                guard check.isSafe else { throw FileOperationError.rejected(check.reason ?? "Elemento protegido dentro de la carpeta") }
                // removeItem elimina el enlace interno, nunca recorre su destino.
                if try child.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == true { continue }
                try validateTree(child, settings: settings)
            }
        }
    }

    public static func remove(_ target: FileOperationTarget, settings: LumaCleanSettings,
                              permanently: Bool = false, actions: FileOperationActions = .system) throws -> String {
        guard let expected = target.snapshot else {
            throw FileOperationError.rejected("No se pudo verificar el archivo al escanear. Vuelve a escanear: \(target.url.path)")
        }
        guard try FileSnapshot.capture(target.url) == expected else {
            throw FileOperationError.rejected("El elemento cambió desde el escaneo. Vuelve a escanear: \(target.url.path)")
        }
        try validateTree(target.url, settings: settings)
        if settings.dryRunMode { return "SimulatedDryRun" }
        guard try FileSnapshot.capture(target.url) == expected else { throw FileOperationError.rejected("El elemento cambió durante la validación") }
        if settings.useTrash && !permanently {
            try actions.trash(target.url)
            return "MovedToTrash"
        }
        try actions.delete(target.url)
        return "PermanentlyDeleted"
    }

    public static func run(_ targets: [FileOperationTarget], module: String,
                           settings: LumaCleanSettings, permanently: Bool = false, actions: FileOperationActions = .system) -> (cleanedBytes: Int64, errors: [String]) {
        var bytes: Int64 = 0
        var errors: [String] = []
        var entries: [AuditLogEntry] = []
        for target in nonOverlapping(targets, url: { $0.url }) {
            if Task.isCancelled { errors.append("Operación cancelada; quedan elementos sin procesar."); break }
            do {
                let action = try remove(target, settings: settings, permanently: permanently, actions: actions)
                bytes += target.size
                entries.append(AuditLogEntry(module: module, filePath: target.url.path, sizeBytes: target.size, action: action, success: true))
            } catch {
                let message = "\(target.url.path): \(error.localizedDescription)"
                errors.append(message)
                entries.append(AuditLogEntry(module: module, filePath: target.url.path, sizeBytes: 0, action: "FailedOrBlocked", success: false, message: message))
            }
        }
        AuditLogger.shared.logSession(module: module, action: settings.dryRunMode ? "Simulación" : (settings.useTrash && !permanently ? "Mover a Papelera" : "Eliminar permanentemente"), totalBytes: bytes, items: entries, errors: errors)
        if !settings.dryRunMode { SystemMetrics.shared.invalidateTrashCache() }
        return (bytes, errors)
    }
}
