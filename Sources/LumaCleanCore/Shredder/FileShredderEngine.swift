import Foundation
import Darwin

public final class FileShredderEngine {
    private let scope: DeletionScope
    public init(scope: DeletionScope = .userFiles()) { self.scope = scope }
    /// Sobrescritura lógica. No garantiza eliminación física en SSD, snapshots o copias.
    public func shred(url: URL, passes: Int = 1) -> (success: Bool, message: String) {
        let settings = SettingsManager.shared.settings
        do {
            try FileOperations.validateTree(url, settings: settings, scope: scope)
            let snapshot = try FileSnapshot.capture(url)
            var info = stat()
            guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1 else {
                throw FileOperationError.rejected("Selecciona un archivo regular sin enlaces duros. No se sobrescriben carpetas ni enlaces.")
            }
            if settings.dryRunMode {
                AuditLogger.shared.log(module: "Triturador", filePath: url.path, sizeBytes: snapshot.size, action: "SimulatedDryRun", success: true)
                return (true, "Simulación: archivo conservado")
            }
            let descriptor = open(url.path, O_WRONLY | O_NOFOLLOW)
            guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
            let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
            defer { try? handle.close() }
            guard fstat(descriptor, &info) == 0, info.st_dev == snapshot.device, info.st_ino == snapshot.inode, info.st_nlink == 1,
                  try FileSnapshot.capture(url) == snapshot else { throw FileOperationError.rejected("El archivo cambió antes de abrirlo") }
            let chunk = Data(count: 64 * 1024)
            for _ in 0..<max(1, min(passes, 3)) {
                try handle.seek(toOffset: 0)
                var remaining = snapshot.size
                while remaining > 0 {
                    let count = Int(min(remaining, Int64(chunk.count)))
                    try handle.write(contentsOf: chunk.prefix(count))
                    remaining -= Int64(count)
                }
                try handle.synchronize()
            }
            let current = try FileSnapshot.capture(url)
            guard current.device == snapshot.device, current.inode == snapshot.inode else { throw FileOperationError.rejected("La ruta fue sustituida durante la sobrescritura") }
            _ = try FileOperations.remove(FileOperationTarget(url: url, size: current.size, snapshot: current), settings: settings, scope: scope, permanently: true)
            AuditLogger.shared.log(module: "Triturador", filePath: url.path, sizeBytes: snapshot.size, action: "OverwrittenAndDeleted", success: true)
            return (true, "Archivo sobrescrito y eliminado. Pueden persistir copias en SSD, snapshots y respaldos.")
        } catch {
            AuditLogger.shared.log(module: "Triturador", filePath: url.path, sizeBytes: 0, action: "ShredFailed", success: false, message: error.localizedDescription)
            return (false, "No se completó la operación: \(error.localizedDescription)")
        }
    }
}
