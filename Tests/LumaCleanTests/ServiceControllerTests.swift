import Foundation
import LumaCleanCore

extension TestRunner {
    private static func serviceFixture() throws -> (URL, LumaStartupItem) {
        let root = URL(fileURLWithPath: "/tmp/LumaService-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let url = root.appendingPathComponent("test.plist")
        let data = try PropertyListSerialization.data(fromPropertyList: ["Label": "test.luma.fixture", "ProgramArguments": ["/usr/bin/true"], "RunAtLoad": false, "KeepAlive": false], format: .xml, options: 0)
        try data.write(to: url)
        return (root, LumaStartupItem(label: "test.luma.fixture", name: "fixture", plistURL: url, itemType: .userAgent, executablePath: "/usr/bin/true"))
    }
    static func testEnableDisablePreservesPlistAndVerifiesState() throws {
        let (root, item) = try serviceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let original = try Data(contentsOf: item.plistURL)
        var disabled = true
        var loaded = false
        var commands: [[String]] = []
        let service = ServiceController { args in
            commands.append(args)
            switch args[0] {
            case "print-disabled": return ServiceCommandResult(status: 0, output: "\"test.luma.fixture\" => \(disabled ? "disabled" : "enabled")")
            case "print": return ServiceCommandResult(status: loaded ? 0 : 113)
            case "enable": disabled = false
            case "disable": disabled = true
            case "bootstrap": loaded = true
            case "bootout": loaded = false
            default: assertTrue(false, "Comando inesperado")
            }
            return ServiceCommandResult(status: 0)
        }
        var settings = LumaCleanSettings.default
        settings.whitelist = []; settings.excludedVolumes = []
        assertTrue(service.setEnabled(item, enabled: true, settings: settings).success)
        assertTrue(loaded); assertFalse(disabled)
        assertTrue(service.setEnabled(item, enabled: false, settings: settings).success)
        assertFalse(loaded); assertTrue(disabled)
        assertEqual(try Data(contentsOf: item.plistURL), original, "RunAtLoad y condiciones del servicio no se reescriben")
        assertFalse(commands.contains { ["load", "unload"].contains($0[0]) })
    }
    static func testBootstrapFailureRestoresPolicyAndReportsFailure() throws {
        let (root, item) = try serviceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        var disabled = true
        let service = ServiceController { args in
            switch args[0] {
            case "print-disabled": return ServiceCommandResult(status: 0, output: "\"test.luma.fixture\" => \(disabled)")
            case "print": return ServiceCommandResult(status: 113)
            case "enable": disabled = false
            case "disable": disabled = true
            case "bootstrap": return ServiceCommandResult(status: 5, output: "Fixture bootstrap failure")
            default: break
            }
            return ServiceCommandResult(status: 0)
        }
        let result = service.setEnabled(item, enabled: true, settings: .default)
        assertFalse(result.success)
        assertTrue(result.message.contains("código 5"))
        assertTrue(disabled)
    }
    static func testDryRunChangedFileAndAdminRestrictionNeverInvokeCommands() throws {
        let (root, item) = try serviceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        var calls = 0
        let service = ServiceController { _ in calls += 1; return ServiceCommandResult(status: 0) }
        var settings = LumaCleanSettings.default
        settings.dryRunMode = true
        assertTrue(service.setEnabled(item, enabled: false, settings: settings).success)
        assertEqual(calls, 0)
        let daemon = LumaStartupItem(label: item.id, name: item.name, plistURL: item.plistURL, itemType: .systemDaemon, executablePath: nil)
        settings.dryRunMode = false
        assertFalse(service.setEnabled(daemon, enabled: false, settings: settings).success)
        try Data("changed".utf8).write(to: item.plistURL, options: .atomic)
        assertFalse(service.setEnabled(item, enabled: false, settings: settings).success)
        assertEqual(calls, 0)
    }
    static func testPermissionFailureIsNotTreatedAsMissingService() throws {
        let (root, item) = try serviceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        var mutations = 0
        let service = ServiceController { args in
            if args[0] == "print-disabled" { return ServiceCommandResult(status: 0) }
            if args[0] == "print" { return ServiceCommandResult(status: 1, output: "Not permitted") }
            mutations += 1; return ServiceCommandResult(status: 0)
        }
        assertFalse(service.setEnabled(item, enabled: false, settings: .default).success)
        assertEqual(mutations, 0)
    }
    static func testBootoutFailureAndFailedRollbackAreVisible() throws {
        let (root, item) = try serviceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let service = ServiceController { args in
            switch args[0] {
            case "print-disabled": return ServiceCommandResult(status: 0, output: "\"test.luma.fixture\" => enabled")
            case "print": return ServiceCommandResult(status: 0)
            case "bootout": return ServiceCommandResult(status: 5, output: "Fixture bootout failure")
            case "enable": return ServiceCommandResult(status: 1, output: "Fixture rollback failure")
            default: return ServiceCommandResult(status: 0)
            }
        }
        let result = service.setEnabled(item, enabled: false, settings: .default)
        assertFalse(result.success)
        assertTrue(result.message.contains("código 5"))
        assertTrue(result.message.contains("Restauración incompleta"))
    }

    static func testAdministratorScriptSafetyAndSyntax() throws {
        let (root, item) = try serviceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let snapshot = try FileSnapshot.capture(item.plistURL)
        let path = URL(fileURLWithPath: "/Library/LaunchDaemons/test 'quoted'$(not-executed).plist")
        for action in [AdministratorService.Action.enable, .disable, .remove] {
            let source = try AdministratorService.script(action: action, path: path, label: "test.luma.fixture", snapshot: snapshot)
            assertTrue(source.contains("/bin/launchctl"))
            assertTrue(source.contains("El propietario debe ser root"))
            assertTrue(source.contains("Restauración incompleta"))
            assertFalse(source.contains("sudo "))
            let scriptURL = root.appendingPathComponent("validate.sh")
            try source.write(to: scriptURL, atomically: true, encoding: .utf8)
            let shell = Process()
            shell.executableURL = URL(fileURLWithPath: "/bin/sh")
            shell.arguments = ["-n", scriptURL.path]
            try shell.run(); shell.waitUntilExit()
            assertEqual(shell.terminationStatus, 0)
            // Compila AppleScript; no lo ejecuta ni solicita autorización.
            let parser = Process()
            parser.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
            parser.arguments = ["-o", root.appendingPathComponent("validate.scpt").path, "-e", AdministratorService.appleScript(for: source)]
            try parser.run(); parser.waitUntilExit()
            assertEqual(parser.terminationStatus, 0)
        }
        for (badPath, label) in [(item.plistURL, "test.luma.fixture"), (path, "com.apple.protected"), (path, "test;rm")] {
            do { _ = try AdministratorService.script(action: .enable, path: badPath, label: label, snapshot: snapshot); assertTrue(false, "Petición peligrosa aceptada") }
            catch { }
        }
        try AdministratorService.validateResponse(ServiceCommandResult(status: 0, output: "LUMACLEAN_ADMIN_OK\n"))
        for result in [ServiceCommandResult(status: 1, output: "User canceled. (-128)"), ServiceCommandResult(status: 0, output: "sin confirmación"), ServiceCommandResult(status: 1, output: "LUMACLEAN_ADMIN_OK")] {
            do { try AdministratorService.validateResponse(result); assertTrue(false, "Se aceptó un fallo de autorización") }
            catch { }
        }
        var authorizationCalls = 0
        let service = AdministratorService { _ in authorizationCalls += 1; return ServiceCommandResult(status: 0, output: "LUMACLEAN_ADMIN_OK") }
        let forbidden = LumaStartupItem(label: "com.apple.fixture", name: "protected", plistURL: item.plistURL, itemType: .systemDaemon, executablePath: nil, isProtected: true)
        assertFalse(service.perform(forbidden, action: .enable, settings: .default).success)
        assertEqual(authorizationCalls, 0)
        print("   ✓ Autorización: scripts válidos, cancelación y peticiones restringidas comprobadas sin ejecutar como root.")
    }

    static func testAdministratorTransactionWithTemporaryCommands() throws {
        let (root, item) = try serviceFixture()
        defer { try? FileManager.default.removeItem(at: root) }
        let snapshot = try FileSnapshot.capture(item.plistURL)
        let expected = "\(snapshot.device):\(snapshot.inode):\(snapshot.size):\(snapshot.modifiedSeconds):\(snapshot.changedSeconds)"
        let launchctl = root.appendingPathComponent("launchctl-fixture")
        let stat = root.appendingPathComponent("stat-fixture")
        let plist = root.appendingPathComponent("plist-fixture")
        let disabled = root.appendingPathComponent("disabled")
        let loaded = root.appendingPathComponent("loaded")
        let fail = root.appendingPathComponent("fail-bootstrap")
        let q = AdministratorService.shellQuote
        let fakeLaunchctl = """
        #!/bin/sh
        case "$1" in
          print-disabled) if [ "$(cat \(q(disabled.path)))" = 1 ]; then echo '\"test.luma.fixture\" => disabled'; else echo '\"test.luma.fixture\" => enabled'; fi ;;
          print) [ "$(cat \(q(loaded.path)))" = 1 ] || exit 113 ;;
          enable) echo 0 > \(q(disabled.path)) ;;
          disable) echo 1 > \(q(disabled.path)) ;;
          bootstrap) [ ! -f \(q(fail.path)) ] || exit 5; echo 1 > \(q(loaded.path)) ;;
          bootout) echo 0 > \(q(loaded.path)) ;;
          *) exit 90 ;;
        esac
        """
        let fakeStat = """
        #!/bin/sh
        case "$2" in '%u') echo 0 ;; '%Lp') echo 644 ;; *) echo \(q(expected)) ;; esac
        """
        let fakePlist = """
        #!/bin/sh
        case "$2" in 'Print :Label') echo test.luma.fixture ;; 'Print :Disabled') echo false ;; *) echo /usr/bin/true ;; esac
        """
        for (url, text) in [(launchctl, fakeLaunchctl), (stat, fakeStat), (plist, fakePlist)] {
            try text.write(to: url, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        }
        func reset() throws {
            try "1".write(to: disabled, atomically: true, encoding: .utf8)
            try "0".write(to: loaded, atomically: true, encoding: .utf8)
        }
        func execute(_ action: AdministratorService.Action) throws -> (Int32, String) {
            let sourcePath = URL(fileURLWithPath: "/Library/LaunchDaemons/test.luma.fixture.plist")
            var script = try AdministratorService.script(action: action, path: sourcePath, label: item.id, snapshot: snapshot)
            // Solo el harness de prueba sustituye las fronteras con macOS; no obtiene root.
            script = script.replacingOccurrences(of: q(sourcePath.path), with: q(item.plistURL.path))
                .replacingOccurrences(of: "/bin/launchctl", with: q(launchctl.path))
                .replacingOccurrences(of: "/usr/bin/stat", with: q(stat.path))
                .replacingOccurrences(of: "/usr/libexec/PlistBuddy", with: q(plist.path))
            let file = root.appendingPathComponent("transaction.sh")
            try script.write(to: file, atomically: true, encoding: .utf8)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = [file.path]
            let pipe = Pipe(); process.standardOutput = pipe; process.standardError = pipe
            try process.run(); process.waitUntilExit()
            return (process.terminationStatus, String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self))
        }
        try reset()
        let enabled = try execute(.enable)
        assertEqual(enabled.0, 0, enabled.1)
        assertEqual(try String(contentsOf: disabled).trimmingCharacters(in: .whitespacesAndNewlines), "0")
        assertEqual(try String(contentsOf: loaded).trimmingCharacters(in: .whitespacesAndNewlines), "1")
        let stopped = try execute(.disable)
        assertEqual(stopped.0, 0, stopped.1)
        assertEqual(try String(contentsOf: disabled).trimmingCharacters(in: .whitespacesAndNewlines), "1")
        assertEqual(try String(contentsOf: loaded).trimmingCharacters(in: .whitespacesAndNewlines), "0")
        try Data().write(to: fail)
        let failed = try execute(.enable)
        assertFalse(failed.0 == 0)
        assertEqual(try String(contentsOf: disabled).trimmingCharacters(in: .whitespacesAndNewlines), "1")
        assertEqual(try String(contentsOf: loaded).trimmingCharacters(in: .whitespacesAndNewlines), "0")
        try FileManager.default.removeItem(at: fail)
        let removed = try execute(.remove)
        assertEqual(removed.0, 0, removed.1)
        assertFalse(FileManager.default.fileExists(atPath: item.plistURL.path))
        print("   ✓ Transacción de administrador y recuperación ejecutadas con comandos y archivos temporales, sin root.")
    }

}
