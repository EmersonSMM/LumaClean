import Foundation
import Darwin

/// Entrada de directorio leída con `getattrlistbulk` (una llamada devuelve cientos de entradas con sus atributos).
struct BulkEntry {
    enum Kind { case regular, directory, symlink, other }
    let name: String
    let kind: Kind
    let device: Int32
    let fileID: UInt64
    let linkCount: UInt32
    let allocatedSize: Int64
}

enum BulkDirectory {
    /// Lee un directorio llamando a `body` por cada entrada. Devuelve 0 o el `errno` de la apertura o lectura.
    @discardableResult
    static func read(_ path: String, _ body: (BulkEntry) -> Void) -> Int32 {
        let fd = open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { return errno }
        defer { close(fd) }

        var list = attrlist()
        list.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT)
        list.commonattr = attrgroup_t(ATTR_CMN_RETURNED_ATTRS) | attrgroup_t(ATTR_CMN_ERROR) | attrgroup_t(ATTR_CMN_NAME)
            | attrgroup_t(ATTR_CMN_DEVID) | attrgroup_t(ATTR_CMN_OBJTYPE) | attrgroup_t(ATTR_CMN_FILEID)
        list.fileattr = attrgroup_t(ATTR_FILE_LINKCOUNT) | attrgroup_t(ATTR_FILE_ALLOCSIZE)

        let capacity = 256 * 1024
        let buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 8)
        defer { buffer.deallocate() }

        while true {
            let count = getattrlistbulk(fd, &list, buffer, capacity, 0)
            if count < 0 { return errno }
            if count == 0 { return 0 }
            var entry = UnsafeRawPointer(buffer)
            for _ in 0..<Int(count) {
                let length = Int(entry.loadUnaligned(as: UInt32.self))
                var cursor = 4
                let returnedCommon = entry.loadUnaligned(fromByteOffset: cursor, as: UInt32.self)
                let returnedFile = entry.loadUnaligned(fromByteOffset: cursor + 12, as: UInt32.self)
                cursor += 20 // attribute_set_t: 5 × UInt32

                var failed = false
                if returnedCommon & attrgroup_t(ATTR_CMN_ERROR) != 0 {
                    failed = entry.loadUnaligned(fromByteOffset: cursor, as: UInt32.self) != 0
                    cursor += 4
                }
                var name = ""
                if returnedCommon & attrgroup_t(ATTR_CMN_NAME) != 0 {
                    let offset = Int(entry.loadUnaligned(fromByteOffset: cursor, as: Int32.self))
                    let nameLength = Int(entry.loadUnaligned(fromByteOffset: cursor + 4, as: UInt32.self))
                    if nameLength > 1 {
                        let bytes = UnsafeBufferPointer(start: (entry + cursor + offset).assumingMemoryBound(to: UInt8.self), count: nameLength - 1)
                        name = String(decoding: bytes, as: UTF8.self)
                    }
                    cursor += 8
                }
                var device: Int32 = 0
                if returnedCommon & attrgroup_t(ATTR_CMN_DEVID) != 0 {
                    device = entry.loadUnaligned(fromByteOffset: cursor, as: Int32.self); cursor += 4
                }
                var objectType: UInt32 = 0
                if returnedCommon & attrgroup_t(ATTR_CMN_OBJTYPE) != 0 {
                    objectType = entry.loadUnaligned(fromByteOffset: cursor, as: UInt32.self); cursor += 4
                }
                var fileID: UInt64 = 0
                if returnedCommon & attrgroup_t(ATTR_CMN_FILEID) != 0 {
                    fileID = entry.loadUnaligned(fromByteOffset: cursor, as: UInt64.self); cursor += 8
                }
                var linkCount: UInt32 = 1
                if returnedFile & attrgroup_t(ATTR_FILE_LINKCOUNT) != 0 {
                    linkCount = entry.loadUnaligned(fromByteOffset: cursor, as: UInt32.self); cursor += 4
                }
                var allocated: Int64 = 0
                if returnedFile & attrgroup_t(ATTR_FILE_ALLOCSIZE) != 0 {
                    allocated = entry.loadUnaligned(fromByteOffset: cursor, as: Int64.self); cursor += 8
                }
                if !failed && !name.isEmpty {
                    let kind: BulkEntry.Kind
                    switch objectType {
                    case UInt32(VREG.rawValue): kind = .regular
                    case UInt32(VDIR.rawValue): kind = .directory
                    case UInt32(VLNK.rawValue): kind = .symlink
                    default: kind = .other
                    }
                    body(BulkEntry(name: name, kind: kind, device: device, fileID: fileID, linkCount: linkCount, allocatedSize: allocated))
                }
                entry += length
            }
        }
    }
}

/// Rutas que macOS protege siempre (SIP, índices internos): que no se puedan leer es normal y no es algo que el usuario pueda arreglar.
public enum ExpectedProtection {
    private static let prefixes = [
        "/System/", "/private/var/db/", "/private/var/protected", "/private/var/vm", "/private/var/folders/zz",
        "/Library/Apple/", "/Volumes/", "/dev/", "/.vol/", "/cores", "/private/var/networkd", "/private/var/audit",
        "/private/var/root", "/private/var/mobile", "/private/var/spool", "/private/var/at", "/private/var/agentx",
        "/private/etc/", "/private/var/run", "/usr/sbin/", "/Library/Application Support/com.apple.TCC"
    ]
    private static let names: Set<String> = [
        ".Spotlight-V100", ".fseventsd", ".DocumentRevisions-V100", ".Trashes", ".TemporaryItems",
        ".PreviousSystemInformation", ".MobileBackups", "com.apple.TCC", ".DS_Store", "CloudStorage"
    ]
    public static func matches(_ path: String) -> Bool {
        let normalized = path.hasPrefix("/System/Volumes/Data/") ? String(path.dropFirst("/System/Volumes/Data".count)) : path
        let withSlash = normalized.hasSuffix("/") ? normalized : normalized + "/"
        if prefixes.contains(where: { withSlash.hasPrefix($0) }) { return true }
        return names.contains((normalized as NSString).lastPathComponent)
    }
}

/// Estado compartido de un recorrido: exclusiones, enlaces duros ya contados y diagnóstico.
final class ScanContext: @unchecked Sendable {
    let diagnostics: ScanDiagnostics
    let rootDevice: Int32?
    private let excludedPaths: [String]
    private let excludedNames: Set<String>
    private let lock = NSLock()
    private var seenLinks = Set<UInt64>()

    init(diagnostics: ScanDiagnostics, settings: LumaCleanSettings, rootDevice: Int32?) {
        self.diagnostics = diagnostics
        self.rootDevice = rootDevice
        var paths: [String] = []
        var names = Set<String>()
        for item in settings.whitelist + settings.excludedVolumes {
            let expanded = (item.trimmingCharacters(in: .whitespacesAndNewlines) as NSString).expandingTildeInPath
            guard !expanded.isEmpty else { continue }
            if expanded.hasPrefix("/") {
                paths.append(expanded)
                paths.append(SecurityGuard.canonicalPath(URL(fileURLWithPath: expanded)))
            } else if !expanded.contains("/") {
                names.insert(expanded)
            }
        }
        excludedPaths = paths
        excludedNames = names
    }

    func isExcluded(_ path: String) -> Bool {
        if excludedPaths.isEmpty && excludedNames.isEmpty { return false }
        if excludedPaths.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) { return true }
        return !excludedNames.isEmpty && path.split(separator: "/").contains { excludedNames.contains(String($0)) }
    }

    /// Un enlace duro se cuenta una sola vez por escaneo.
    func firstSight(device: Int32, fileID: UInt64) -> Bool {
        let key = (UInt64(UInt32(bitPattern: device)) << 40) ^ fileID
        lock.lock(); defer { lock.unlock() }
        return seenLinks.insert(key).inserted
    }

    func record(path: String, errno code: Int32, optional: Bool = false) {
        // Archivos que desaparecen durante el recorrido son normales; no son un problema de permisos.
        if code == ENOENT || code == ENOTDIR || code == ESTALE { return }
        if (code == EPERM || code == EACCES) && ExpectedProtection.matches(path) { return }
        diagnostics.record(URL(fileURLWithPath: path), POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO), optional: optional)
    }

    /// Tamaño asignado de un directorio, de forma recursiva y sin seguir enlaces simbólicos ni cruzar a otros volúmenes.
    func directorySize(_ path: String) -> Int64 {
        if Task.isCancelled || isExcluded(path) { return 0 }
        var total: Int64 = 0
        var subdirectories: [String] = []
        let failure = BulkDirectory.read(path) { entry in
            switch entry.kind {
            case .regular:
                if entry.linkCount > 1 && !firstSight(device: entry.device, fileID: entry.fileID) { return }
                total += entry.allocatedSize
            case .directory:
                if let root = rootDevice, entry.device != root { return }
                subdirectories.append(entry.name)
            default:
                return
            }
        }
        if failure != 0 { record(path: path, errno: failure) }
        for name in subdirectories {
            if Task.isCancelled { return total }
            total += directorySize(path == "/" ? "/" + name : path + "/" + name)
        }
        return total
    }
}
