import Foundation
import Darwin

/// Operaciones puntuales con autorización del sistema. No instala un daemon privilegiado.
public final class AdministratorService {
    public enum Action { case enable, disable, remove }
    public typealias Authorizer = (String) throws -> ServiceCommandResult
    private let authorizer: Authorizer
    public init(authorizer: Authorizer? = nil) { self.authorizer = authorizer ?? Self.authorize }

    public static func shellQuote(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'" }
    public static func appleScript(for shell: String) -> String {
        let escaped = shell.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "\\r")
        return "do shell script \"" + escaped + "\" with administrator privileges"
    }
    private static func authorize(_ shell: String) throws -> ServiceCommandResult {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LumaAdmin-" + UUID().uuidString)
        _ = FileManager.default.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600])
        defer { try? FileManager.default.removeItem(at: url) }
        let output = try FileHandle(forWritingTo: url)
        defer { try? output.close() }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", appleScript(for: shell)]
        process.standardOutput = output; process.standardError = output
        try process.run()
        let deadline = Date().addingTimeInterval(180)
        while process.isRunning && Date() < deadline { usleep(30_000) }
        if process.isRunning {
            process.terminate(); usleep(100_000)
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
            throw FileOperationError.rejected("La autorización excedió el tiempo de espera. Recarga la lista para comprobar el estado.")
        }
        process.waitUntilExit()
        let input = try FileHandle(forReadingFrom: url)
        defer { try? input.close() }
        let data = try input.read(upToCount: 64 * 1024) ?? Data()
        return ServiceCommandResult(status: process.terminationStatus, output: String(decoding: data, as: UTF8.self))
    }

    /// El script solo permite un plist regular, instalado por root, de terceros en LaunchDaemons.
    /// Revalida ruta, propietario, permisos, Label e identidad ya dentro de la autorización.
    public static func script(action: Action, path: URL, label: String, snapshot: FileSnapshot, type: LumaStartupType = .systemDaemon) throws -> String {
        let directory = type == .systemDaemon ? "/Library/LaunchDaemons" : "/Library/LaunchAgents"
        let domain = type == .systemDaemon ? "system" : "gui/\(getuid())"
        guard type == .systemDaemon || type == .systemAgent else { throw FileOperationError.rejected("Tipo de servicio no permitido") }
        guard path.standardizedFileURL.path == path.path, path.deletingLastPathComponent().path == directory,
              path.pathExtension == "plist", !label.hasPrefix("com.apple."), !label.isEmpty,
              label.range(of: #"^[A-Za-z0-9][A-Za-z0-9._-]*$"#, options: .regularExpression) != nil else {
            throw FileOperationError.rejected("Solo se admiten servicios de terceros instalados en /Library/LaunchDaemons o /Library/LaunchAgents")
        }
        let operation: String
        switch action {
        case .enable:
            operation = """
            MUTATED=1
            /bin/launchctl enable "$TARGET"
            if [ "$OLD_LOADED" = 0 ]; then /bin/launchctl bootstrap "$DOMAIN" "$PLIST"; fi
            [ "$(disabled_state)" = 0 ] || { echo "macOS no confirmó la habilitación" >&2; exit 1; }
            /bin/launchctl print "$TARGET" >/dev/null
            """
        case .disable:
            operation = """
            MUTATED=1
            /bin/launchctl disable "$TARGET"
            if [ "$OLD_LOADED" = 1 ]; then /bin/launchctl bootout "$TARGET"; fi
            [ "$(disabled_state)" = 1 ] || { echo "macOS no confirmó la deshabilitación" >&2; exit 1; }
            [ "$(loaded_state)" = 0 ] || { echo "El servicio sigue cargado" >&2; exit 1; }
            """
        case .remove:
            operation = """
            MUTATED=1
            if [ "$OLD_LOADED" = 1 ]; then /bin/launchctl bootout "$TARGET"; fi
            [ "$(loaded_state)" = 0 ] || { echo "El servicio sigue cargado" >&2; exit 1; }
            [ "$(/usr/bin/stat -f '%d:%i:%z:%m:%c' "$PLIST")" = "$EXPECTED" ] || { echo "El plist cambió" >&2; exit 1; }
            /bin/rm -- "$PLIST"
            """
        }
        return """
        set -eu
        PATH=/usr/bin:/bin:/usr/sbin:/sbin
        PLIST=\(shellQuote(path.path))
        LABEL=\(shellQuote(label))
        DOMAIN=\(shellQuote(domain))
        SERVICE_DIRECTORY=\(shellQuote(directory))
        TARGET="$DOMAIN/$LABEL"
        EXPECTED=\(shellQuote("\(snapshot.device):\(snapshot.inode):\(snapshot.size):\(snapshot.modifiedSeconds):\(snapshot.changedSeconds)"))
        fail() { echo "$1" >&2; exit 1; }
        [ ! -L /Library ] && [ ! -L "$SERVICE_DIRECTORY" ] || fail "Directorio simbólico no permitido"
        [ ! -L "$PLIST" ] && [ -f "$PLIST" ] || fail "El plist debe ser un archivo regular"
        for entry in /Library "$SERVICE_DIRECTORY" "$PLIST"; do
            [ "$(/usr/bin/stat -f '%u' "$entry")" = 0 ] || fail "El propietario debe ser root"
            MODE=$(/usr/bin/stat -f '%Lp' "$entry")
            [ "$((0$MODE & 022))" = 0 ] || fail "No se permiten archivos o directorios modificables por otros usuarios"
        done
        [ "$(/usr/bin/stat -f '%d:%i:%z:%m:%c' "$PLIST")" = "$EXPECTED" ] || fail "El archivo cambió desde el escaneo"
        [ "$(/usr/libexec/PlistBuddy -c 'Print :Label' "$PLIST")" = "$LABEL" ] || fail "Label distinto del escaneado"
        PROGRAM=$(/usr/libexec/PlistBuddy -c 'Print :Program' "$PLIST" 2>/dev/null || /usr/libexec/PlistBuddy -c 'Print :ProgramArguments:0' "$PLIST")
        case "$PROGRAM" in /System/*) fail "Ejecutable protegido de Apple" ;; esac
        loaded_state() {
            if /bin/launchctl print "$TARGET" >/dev/null 2>&1; then echo 1; else
                CODE=$?; [ "$CODE" = 113 ] || { echo "No se pudo consultar el servicio: $CODE" >&2; return "$CODE"; }; echo 0
            fi
        }
        disabled_state() {
            STATES=$(/bin/launchctl print-disabled "$DOMAIN") || return $?
            LINE=$(printf '%s\\n' "$STATES" | /usr/bin/grep -F "\\"$LABEL\\" =>" || true)
            case "$LINE" in
                *'=> disabled'*|*'=> true'*) echo 1 ;;
                *'=> enabled'*|*'=> false'*) echo 0 ;;
                *) if [ "$(/usr/libexec/PlistBuddy -c 'Print :Disabled' "$PLIST" 2>/dev/null || true)" = true ]; then echo 1; else echo 0; fi ;;
            esac
        }
        OLD_LOADED=$(loaded_state)
        OLD_DISABLED=$(disabled_state)
        MUTATED=0
        rollback() {
            CODE=$?
            trap - EXIT
            if [ "$CODE" != 0 ] && [ "$MUTATED" = 1 ]; then
                set +e
                echo "No se completó la operación; restaurando estado anterior" >&2
                if [ "$OLD_DISABLED" = 1 ]; then /bin/launchctl disable "$TARGET"; else /bin/launchctl enable "$TARGET"; fi
                [ "$?" = 0 ] || echo "Restauración incompleta de la política de inicio" >&2
                CURRENT=$(loaded_state)
                if [ "$OLD_LOADED" = 1 ] && [ "$CURRENT" = 0 ] && [ -f "$PLIST" ]; then
                    /bin/launchctl bootstrap "$DOMAIN" "$PLIST" || echo "No se pudo recargar el servicio" >&2
                elif [ "$OLD_LOADED" = 0 ] && [ "$CURRENT" = 1 ]; then
                    /bin/launchctl bootout "$TARGET" || echo "No se pudo descargar el servicio" >&2
                fi
            fi
            exit "$CODE"
        }
        trap rollback EXIT
        \(operation)
        MUTATED=0
        printf 'LUMACLEAN_ADMIN_OK\\n'
        """
    }

    /// Orden fija, sin datos del usuario, con el diálogo de contraseña de macOS.
    public func restartDNSResponder() -> (success: Bool, message: String) {
        do {
            let result = try authorizer("/usr/bin/killall -HUP mDNSResponder && /bin/echo LUMACLEAN_ADMIN_OK")
            if result.output.contains("(-128)") { return (false, "Autorización cancelada. La caché de mDNSResponder no se vació.") }
            try Self.validateResponse(result)
            return (true, "Caché DNS vaciada por completo.")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    public static func validateResponse(_ result: ServiceCommandResult) throws {
        guard result.status == 0 && result.output.split(whereSeparator: \.isNewline).contains("LUMACLEAN_ADMIN_OK") else {
            if result.output.contains("(-128)") { throw FileOperationError.rejected("Autorización cancelada; no se modificó el servicio") }
            throw FileOperationError.rejected("No se completó la operación de administrador: \(result.output)")
        }
    }

    public func perform(_ item: LumaStartupItem, action: Action, settings: LumaCleanSettings) -> (success: Bool, message: String) {
        do {
            guard (item.itemType == .systemDaemon || item.itemType == .systemAgent), !item.isProtected else { throw FileOperationError.rejected("Servicio protegido o tipo no permitido") }
            try FileOperations.validateTree(item.plistURL, settings: settings)
            guard let expected = item.snapshot, try FileSnapshot.capture(item.plistURL) == expected else { throw FileOperationError.rejected("El archivo cambió. Recarga la lista.") }
            let data = try Data(contentsOf: item.plistURL)
            guard let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any], plist["Label"] as? String == item.id else { throw FileOperationError.rejected("Plist o Label inválido") }
            let source = try Self.script(action: action, path: item.plistURL, label: item.id, snapshot: expected, type: item.itemType)
            if settings.dryRunMode {
                AuditLogger.shared.log(module: "Inicio", filePath: item.plistURL.path, sizeBytes: item.snapshot?.size ?? 0, action: "SimulatedDryRun", success: true)
                return (true, "Simulación: no se solicitó autorización ni se modificó el servicio")
            }
            let result = try authorizer(source)
            try Self.validateResponse(result)
            AuditLogger.shared.log(module: "Inicio", filePath: item.plistURL.path, sizeBytes: item.snapshot?.size ?? 0, action: action == .remove ? "AdministratorPermanentlyDeleted" : (action == .enable ? "AdministratorEnabled" : "AdministratorDisabled"), success: true)
            return (true, action == .remove ? "Servicio descargado y plist eliminado permanentemente" : "Estado del servicio actualizado y comprobado con autorización de administrador")
        } catch {
            AuditLogger.shared.log(module: "Inicio", filePath: item.plistURL.path, sizeBytes: 0, action: "AdministratorServiceFailed", success: false, message: error.localizedDescription)
            return (false, error.localizedDescription)
        }
    }
}
