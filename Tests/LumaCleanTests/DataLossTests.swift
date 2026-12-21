import Foundation
import AppKit
import LumaCleanCore

/// Regresiones de los riesgos de pérdida de datos. Todo ocurre en carpetas temporales propias.
extension TestRunner {
    static func testDataLossRegressions() async {
        print("🧪 Riesgos de pérdida de datos: alcance, carpetas raíz, ajustes, duplicados y memoria…")
        let fm = FileManager.default
        let root = URL(fileURLWithPath: "/tmp/LumaDataLoss-" + UUID().uuidString)
        let savedSettings = SettingsManager.shared.exportSettingsJSON()!
        defer {
            _ = SettingsManager.shared.importSettingsJSON(savedSettings)
            try? fm.removeItem(at: root)
        }
        do {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            try checkSettingsSurviveOldAndDamagedFiles(root)
            checkProtectedFoldersAndScopes(root)
            try await checkSmartScanNeverOffersItsRootFolders(root)
            checkMemoryOnlyOffersOrdinaryApps()
            try checkSymbolicLinksDoNotBlockOrEscape(root)
            checkSummariesReportWhatHappened()
            await checkDNSFlushReportsFailures()
            checkPermissionMatrix()
            checkUninstallerMatching(root)
            try await checkPrivacyCoversProfilesAndOpenBrowsers(root)
} catch { assertTrue(false, "Regresión de pérdida de datos: \(error)") }
        print("   ✓ Riesgos de pérdida de datos cubiertos.")
    }

    private static func checkSettingsSurviveOldAndDamagedFiles(_ root: URL) throws {
        let url = root.appendingPathComponent("settings.json")
        var old = try JSONSerialization.jsonObject(with: JSONEncoder().encode(LumaCleanSettings.default)) as! [String: Any]
        old["whitelist"] = ["~/Documents/MiProyecto"]
        old.removeValue(forKey: "historyRetentionDays")
        try JSONSerialization.data(withJSONObject: old).write(to: url)
        let upgraded = SettingsLoadResult.read(from: url)
        assertEqual(upgraded.settings.whitelist, ["~/Documents/MiProyecto"], "Un campo nuevo no borra la lista blanca")
        assertEqual(upgraded.settings.historyRetentionDays, LumaCleanSettings.default.historyRetentionDays)
        assertTrue(upgraded.recoveryNotice == nil)

        try Data("{ dañado".utf8).write(to: url)
        let damaged = SettingsLoadResult.read(from: url)
        assertTrue(damaged.settings.dryRunMode, "Sin lista blanca legible, no se borra nada")
        assertTrue(damaged.recoveryNotice != nil)
        let backups = try FileManager.default.contentsOfDirectory(atPath: root.path).filter { $0.hasPrefix("settings.danado-") }
        assertEqual(backups.count, 1)
        assertEqual(try Data(contentsOf: root.appendingPathComponent(backups[0])), Data("{ dañado".utf8))

        SettingsManager.shared.update(whitelist: ["conservar"])
        assertFalse(SettingsManager.shared.importSettingsJSON("{\"name\": \"otro archivo\"}"))
        assertEqual(SettingsManager.shared.settings.whitelist, ["conservar"])
    }

    private static func checkProtectedFoldersAndScopes(_ root: URL) {
        let home = FileManager.default.homeDirectoryForCurrentUser
        func url(_ path: String) -> URL { home.appendingPathComponent(path) }
        for path in ["Library/Application Support", "Library/Preferences", "Library/Containers", "Library/Group Containers",
                     "Library/Logs", "Library/Caches", "Library/Mail", "Library/Safari/Bookmarks.plist", ".aws", ".config/x"] {
            assertFalse(SecurityGuard.validate(url: url(path)).isSafe, "Debe estar protegido: \(path)")
        }
        assertTrue(SecurityGuard.validate(url: url("Library/Caches/com.example.app")).isSafe)
        assertFalse(SecurityGuard.validate(url: URL(fileURLWithPath: "/Volumes/Disco")).isSafe)

        let files = DeletionScope.userFiles()
        assertTrue(files.allows(url("Downloads/video.mov")))
        assertTrue(files.allows(url("Library/Caches/com.example.app")))
        assertTrue(files.allows(URL(fileURLWithPath: "/Volumes/Disco/video.mov")))
        for path in ["Library/Preferences/com.example.plist", "Library/Application Support/App/datos.db", ".npmrc"] {
            assertFalse(files.allows(url(path)), "Archivos personales no incluye: \(path)")
        }
        assertFalse(files.allows(URL(fileURLWithPath: "/opt/homebrew/bin/tool")))

        let apps = DeletionScope.uninstaller()
        assertTrue(apps.allows(URL(fileURLWithPath: "/Applications/Ejemplo.app")))
        assertTrue(apps.allows(url("Library/Application Support/Ejemplo")))
        assertFalse(apps.allows(url("Library/Application Support")))
        assertFalse(apps.allows(url("Documents/Ejemplo")))

        // Fuera del alcance no se llega a invocar ninguna acción de borrado.
        let file = root.appendingPathComponent("fuera")
        try? Data("x".utf8).write(to: file)
        var calls = 0
        let actions = FileOperationActions(trash: { _ in calls += 1 }, delete: { _ in calls += 1 })
        var settings = LumaCleanSettings.default
        settings.dryRunMode = false
        let result = FileOperations.run([FileOperationTarget(url: file, size: 1, snapshot: try? FileSnapshot.capture(file))],
                                        module: "Test", settings: settings,
                                        scope: .inside([root.appendingPathComponent("otra")]), actions: actions)
        assertFalse(result.errors.isEmpty)
        assertEqual(calls, 0)

        let library = url("Library/Caches/x")
        assertTrue(DeletionScope.isManagedArea(library, scanRoot: SystemMetrics.defaultScanRoot))
        assertFalse(DeletionScope.isManagedArea(library, scanRoot: url("Library/Caches")))
        assertFalse(DeletionScope.isManagedArea(url("Downloads/x"), scanRoot: SystemMetrics.defaultScanRoot))
    }

    private static func checkSmartScanNeverOffersItsRootFolders(_ root: URL) async throws {
        let fm = FileManager.default
        let home = root.appendingPathComponent("home")
        let logs = home.appendingPathComponent("Library/Logs")
        let mail = home.appendingPathComponent("Library/Containers/com.apple.mail/Data/Library/Mail Downloads")
        for folder in [logs.appendingPathComponent("app"), mail] { try fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        for file in [logs.appendingPathComponent("app/uno.log"), logs.appendingPathComponent("dos.log"), mail.appendingPathComponent("adjunto")] {
            try Data(repeating: 1, count: 4096).write(to: file)
        }
        SettingsManager.shared.update(dryRunMode: false, useTrash: false, whitelist: [])
        let engine = SmartScanEngine(home: home)
        // Solo los elementos de la carpeta de prueba: el escaneo también consulta /Library/Logs.
        let fixture = SecurityGuard.canonicalPath(home) + "/"
        let items = await engine.scan { _, _ in }.flatMap { $0.items }.filter { SecurityGuard.canonicalPath($0.url).hasPrefix(fixture) }
        assertEqual(Set(items.map { $0.name }), Set(["app", "dos.log", "adjunto"]))
        assertFalse(items.first { $0.name == "adjunto" }!.isSelected)
        let cleaned = await engine.clean(items: items) { _, _ in }
        assertTrue(cleaned.errors.isEmpty, cleaned.errors.joined(separator: "; "))
        assertTrue(fm.fileExists(atPath: logs.path), "La carpeta de registros permanece")
        assertEqual(try fm.contentsOfDirectory(atPath: logs.path), [])
        assertTrue(fm.fileExists(atPath: mail.appendingPathComponent("adjunto").path))
    }

    private static func checkSymbolicLinksDoNotBlockOrEscape(_ root: URL) throws {
        let fm = FileManager.default
        let outside = root.appendingPathComponent("destino")
        try Data("intacto".utf8).write(to: outside)
        var settings = LumaCleanSettings.default
        settings.dryRunMode = false
        settings.useTrash = false
        func target(_ url: URL) -> FileOperationTarget {
            FileOperationTarget(url: url, size: 1, snapshot: try? FileSnapshot.capture(url, allowingLink: true))
        }

        // Una carpeta con un enlace hacia el sistema se puede borrar; el destino no se toca.
        let folder = root.appendingPathComponent("cache")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try fm.createSymbolicLink(at: folder.appendingPathComponent("keep"), withDestinationURL: URL(fileURLWithPath: "/usr/bin/true"))
        settings.whitelist = ["keep"]
        var result = FileOperations.run([target(folder)], module: "Test", settings: settings, scope: .inside([root]))
        assertFalse(result.errors.isEmpty, "Un enlace en la lista blanca protege su carpeta")
        settings.whitelist = []
        result = FileOperations.run([target(folder)], module: "Test", settings: settings, scope: .inside([root]))
        assertTrue(result.errors.isEmpty, result.errors.joined(separator: "; "))
        assertFalse(fm.fileExists(atPath: folder.path))
        assertTrue(fm.fileExists(atPath: "/usr/bin/true"))

        // La Papelera vacía enlaces (válidos o rotos) sin seguirlos.
        let trash = root.appendingPathComponent("trash")
        try fm.createDirectory(at: trash, withIntermediateDirectories: true)
        let valid = trash.appendingPathComponent("enlace")
        let broken = trash.appendingPathComponent("roto")
        try fm.createSymbolicLink(at: valid, withDestinationURL: outside)
        try fm.createSymbolicLink(at: broken, withDestinationURL: root.appendingPathComponent("no-existe"))

        result = FileOperations.run([target(valid)], module: "Test", settings: settings, scope: .inside([root]))
        assertFalse(result.errors.isEmpty, "Fuera de la Papelera los enlaces siguen rechazados")
        result = FileOperations.run([target(valid), target(broken)], module: "Test", settings: settings, scope: .trash([trash]), permanently: true)
        assertTrue(result.errors.isEmpty, result.errors.joined(separator: "; "))
        assertEqual(try fm.contentsOfDirectory(atPath: trash.path), [])
        assertEqual(try Data(contentsOf: outside), Data("intacto".utf8))
    }

    private static func checkSummariesReportWhatHappened() {
        var settings = LumaCleanSettings.default
        settings.dryRunMode = false
        let failed = OperationSummary.message(bytes: 0, errors: ["a: denegado"], settings: settings)
        assertTrue(failed.hasPrefix("No se borró nada."), failed)
        let partial = OperationSummary.message(bytes: 10, errors: ["a: denegado"], settings: settings)
        assertTrue(partial.hasPrefix("Completado solo en parte."), partial)
        assertTrue(OperationSummary.message(bytes: 10, errors: [], settings: settings).hasPrefix("Enviado a la Papelera"))
        settings.dryRunMode = true
        assertTrue(OperationSummary.message(bytes: 10, errors: [], settings: settings).hasPrefix("Simulación"))
    }

    private static func checkDNSFlushReportsFailures() async {
        let ok = await SystemMetrics.shared.flushDNS(run: { _, _ in 0 })
        assertTrue(ok.success)
        let noAdmin = await SystemMetrics.shared.flushDNS(run: { path, _ in path.hasSuffix("killall") ? 1 : 0 })
        assertFalse(noAdmin.success, "Sin permisos no se anuncia éxito")
        assertTrue(noAdmin.needsAdmin)
        let broken = await SystemMetrics.shared.flushDNS(run: { _, _ in 1 })
        assertFalse(broken.success)
    }

    private static func checkPermissionMatrix() {
        for feature in [AppFeature.dashboard, .largeFiles, .duplicates, .shredder, .toolkit, .history, .settings] {
            assertTrue(PermissionCenter.missing(for: feature, disk: .denied).isEmpty, "No debe pedir Acceso total: \(feature)")
        }
        for feature in [AppFeature.smartScan, .privacy, .uninstaller, .diskAnalyzer, .emptyTrash] {
            assertFalse(PermissionCenter.missing(for: feature, disk: .denied).isEmpty, "Debe explicar lo que se pierde: \(feature)")
            assertTrue(PermissionCenter.missing(for: feature, disk: .granted).isEmpty)
        }
        assertFalse(PermissionCenter.mayReadTrashInBackground(onboardingDone: false, disk: .granted))
        assertFalse(PermissionCenter.mayReadTrashInBackground(onboardingDone: true, disk: .denied))
        assertTrue(PermissionCenter.mayReadTrashInBackground(onboardingDone: true, disk: .granted))

        var scripts: [String] = []
        let admin = AdministratorService(authorizer: { script in
            scripts.append(script)
            return ServiceCommandResult(status: 1, output: "User canceled. (-128)")
        })
        assertFalse(admin.restartDNSResponder().success, "Cancelar la contraseña no es éxito")
        assertEqual(scripts.count, 1)
    }

    private static func checkUninstallerMatching(_ root: URL) {
        let others: Set<String> = ["com.acme.editor.pro"]
        func belongs(_ entry: String) -> Bool { AppMatching.belongs(entry, to: "com.acme.editor", otherIDs: others) }
        assertTrue(belongs("com.acme.editor"))
        assertTrue(belongs("com.acme.editor.helper.plist"))
        assertFalse(belongs("com.acme.editorial.plist"), "No basta con compartir el principio")
        assertFalse(belongs("com.acme.editor.pro.plist"), "Pertenece a otra app instalada")
        assertFalse(belongs("agente-editor.plist"))
        assertTrue(AppMatching.groupBelongs("AB12CD.com.acme.editor", to: "com.acme.editor"))
        assertFalse(AppMatching.groupBelongs("AB12CD.com.acme.editor.shared", to: "com.acme.editor"))

        let file = root.appendingPathComponent("por-nombre")
        try? Data("x".utf8).write(to: file)
        assertFalse(LumaAppFile(url: file, size: 1, type: .caches, matchedByName: true).isSelected)
        assertFalse(LumaAppFile(url: file, size: 1, type: .launchDaemons).isSelected, "Requiere administrador")

        assertTrue(SecurityGuard.validate(url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Safari/History.db")).isSafe)
        assertFalse(SecurityGuard.validate(url: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Safari/Bookmarks.plist")).isSafe)
        assertTrue(DiskAnalyzerEngine().isCriticalUserFolder(url: URL(fileURLWithPath: "/System/Volumes/Data" + NSHomeDirectory() + "/Documents")))
    }

    private static func checkPrivacyCoversProfilesAndOpenBrowsers(_ root: URL) async throws {
        let fm = FileManager.default
        let home = root.appendingPathComponent("navegadores")
        let profile = home.appendingPathComponent("Library/Application Support/Google/Chrome/Profile 2")
        try fm.createDirectory(at: profile, withIntermediateDirectories: true)
        for name in ["History", "History-wal", "Cookies"] { try Data("datos".utf8).write(to: profile.appendingPathComponent(name)) }
        SettingsManager.shared.update(dryRunMode: false, useTrash: true, whitelist: [])

        var open = true
        let engine = PrivacyEngine(home: home, isRunning: { _ in open })
        var items = engine.scanPrivacyTraces()
        assertEqual(items.count, 2, "Se leen todos los perfiles")
        assertFalse(items.first { $0.url.lastPathComponent == "Cookies" }!.isSelected, "Las cookies no vienen marcadas")
        assertEqual(items.first { $0.url.lastPathComponent == "History" }!.companions.count, 1)

        let blocked = await engine.clean(items: items)
        assertFalse(blocked.errors.isEmpty, "Con el navegador abierto no se borra")
        assertTrue(fm.fileExists(atPath: profile.appendingPathComponent("History").path))

        open = false
        items = engine.scanPrivacyTraces()
        let cleaned = await engine.clean(items: items)
        assertTrue(cleaned.errors.isEmpty, cleaned.errors.joined(separator: "; "))
        assertEqual(try fm.contentsOfDirectory(atPath: profile.path), ["Cookies"])
    }

    private static func checkMemoryOnlyOffersOrdinaryApps() {
        assertTrue(RAMOptimizerEngine.isClosable(bundleID: "com.example.editor", activationPolicy: .regular))
        assertFalse(RAMOptimizerEngine.isClosable(bundleID: "com.google.drivefs", activationPolicy: .accessory))
        assertFalse(RAMOptimizerEngine.isClosable(bundleID: "com.apple.controlcenter", activationPolicy: .prohibited))
        assertFalse(RAMOptimizerEngine.isClosable(bundleID: "com.apple.finder", activationPolicy: .regular))
        assertFalse(RAMOptimizerEngine.isClosable(bundleID: nil, activationPolicy: .regular))
    }
}
