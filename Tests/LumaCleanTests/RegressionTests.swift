import Foundation
import LumaCleanCore

extension TestRunner {
    static func testFileSafetyAndScanning() async {
        print("🧪 Seguridad real con archivos temporales, diagnósticos y duplicados obsoletos…")
        let fm = FileManager.default
        let root = URL(fileURLWithPath: "/tmp").appendingPathComponent("LumaSafety-" + UUID().uuidString)
        let savedSettings = SettingsManager.shared.exportSettingsJSON()!
        defer {
            _ = SettingsManager.shared.importSettingsJSON(savedSettings)
            try? fm.removeItem(at: root)
        }
        do {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            let file = root.appendingPathComponent("file")
            try Data("original".utf8).write(to: file)
            let snapshot = try FileSnapshot.capture(file)
            let target = FileOperationTarget(url: file, size: 8, snapshot: snapshot)
            var settings = LumaCleanSettings.default
            settings.dryRunMode = true
            var actionsCalled = 0
            let noActions = FileOperationActions(trash: { _ in actionsCalled += 1 }, delete: { _ in actionsCalled += 1 })
            let action = try FileOperations.remove(target, settings: settings, scope: .inside([URL(fileURLWithPath: "/tmp")]), actions: noActions)
            assertEqual(action, "SimulatedDryRun")
            assertEqual(actionsCalled, 0)
            assertEqual(try Data(contentsOf: file), Data("original".utf8))

            // Una exclusión anidada impide eliminar la carpeta completa.
            let protected = root.appendingPathComponent("keep")
            try Data("keep".utf8).write(to: protected)
            settings.dryRunMode = false
            settings.whitelist = ["keep"]
            let blocked = FileOperations.run([FileOperationTarget(url: root, size: 12, snapshot: try FileSnapshot.capture(root))], module: "Test", settings: settings, scope: .inside([URL(fileURLWithPath: "/tmp")]), actions: noActions)
            assertFalse(blocked.errors.isEmpty)
            assertTrue(fm.fileExists(atPath: protected.path))
            assertEqual(actionsCalled, 0)

            settings.whitelist = []
            let link = root.appendingPathComponent("link")
            try fm.createSymbolicLink(at: link, withDestinationURL: file)
            assertTrue((try? FileSnapshot.capture(link)) == nil)
            assertEqual(try Data(contentsOf: file), Data("original".utf8))

            // Misma longitud, contenido distinto: la identidad antigua ya no autoriza borrar.
            try Data("modified".utf8).write(to: file, options: .atomic)
            let changed = FileOperations.run([target], module: "Test", settings: settings, scope: .inside([URL(fileURLWithPath: "/tmp")]), actions: noActions)
            assertFalse(changed.errors.isEmpty)
            assertEqual(actionsCalled, 0)

            let trash = root.appendingPathComponent("test-trash")
            try fm.createDirectory(at: trash, withIntermediateDirectories: true)
            let localActions = FileOperationActions(trash: { url in try fm.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent)) }, delete: { try fm.removeItem(at: $0) })
            let current = FileOperationTarget(url: file, size: 8, snapshot: try FileSnapshot.capture(file))
            let moved = try FileOperations.remove(current, settings: settings, scope: .inside([URL(fileURLWithPath: "/tmp")]), actions: localActions)
            assertEqual(moved, "MovedToTrash")
            assertTrue(fm.fileExists(atPath: trash.appendingPathComponent("file").path))

            // Exclusión de solapamientos antes de sumar o limpiar.
            let parent = LumaJunkItem(url: trash, size: 8, category: .userCaches)
            let child = LumaJunkItem(url: trash.appendingPathComponent("file"), size: 8, category: .browserCaches)
            let dedup = SmartScanEngine().deduplicate([LumaJunkGroup(category: .userCaches, items: [parent]), LumaJunkGroup(category: .browserCaches, items: [child])])
            assertEqual(dedup.flatMap { $0.items }.count, 1)
            assertEqual(dedup.reduce(Int64(0)) { $0 + $1.totalSize }, 8)

            let empty = root.appendingPathComponent("empty")
            try fm.createDirectory(at: empty, withIntermediateDirectories: true)
            let large = LargeFilesEngine()
            let noFiles = await large.scan(rootURL: empty, minSizeBytes: 1) { _, _ in }
            assertTrue(noFiles.isEmpty)
            assertTrue(large.diagnostics.issues.isEmpty)
            _ = await large.scan(rootURL: root.appendingPathComponent("missing"), minSizeBytes: 1) { _, _ in }
            assertFalse(large.diagnostics.issues.isEmpty)
            let diagnostics = ScanDiagnostics()
            diagnostics.record(empty, NSError(domain: NSPOSIXErrorDomain, code: 13))
            assertTrue(diagnostics.issues.first!.accessDenied)
            diagnostics.reset()
            try fm.setAttributes([.posixPermissions: 0o000], ofItemAtPath: empty.path)
            _ = FileInventory.size(empty, diagnostics: diagnostics)
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: empty.path)
            assertFalse(diagnostics.issues.isEmpty, "Un directorio sin acceso no puede parecer vacío")

            // Cada pareja debe revalidar tanto la copia preservada como la seleccionada.
            let copies = root.appendingPathComponent("duplicates")
            try fm.createDirectory(at: copies, withIntermediateDirectories: true)
            for name in ["a", "b"] { try Data(repeating: 42, count: 8192).write(to: copies.appendingPathComponent(name)) }
            let engine = DuplicateEngine()
            var groups = await engine.scan(in: copies, minSizeBytes: 1) { _, _ in }
            assertEqual(groups.count, 1)
            SettingsManager.shared.update(dryRunMode: false, useTrash: false, whitelist: [])
            assertTrue(groups[0].items.allSatisfy { !$0.isSelected }, "El escaneo no preselecciona copias")
            groups[0].selectCopies()
            let original = groups[0].items.first { $0.isOriginal }!
            try Data(repeating: 43, count: 8192).write(to: original.url, options: .atomic)
            let stale = await engine.delete(groups: groups)
            assertFalse(stale.errors.isEmpty)
            assertEqual(try fm.contentsOfDirectory(atPath: copies.path).count, 2)
            try Data(repeating: 42, count: 8192).write(to: original.url, options: .atomic)
            groups = await engine.scan(in: copies, minSizeBytes: 1) { _, _ in }
            groups[0].selectCopies()
            let selected = groups[0].items.first { $0.isSelected }!
            try Data(repeating: 44, count: 8192).write(to: selected.url, options: .atomic)
            let changedCopy = await engine.delete(groups: groups)
            assertFalse(changedCopy.errors.isEmpty)
            assertEqual(try fm.contentsOfDirectory(atPath: copies.path).count, 2)
            try Data(repeating: 42, count: 8192).write(to: selected.url, options: .atomic)
            groups = await engine.scan(in: copies, minSizeBytes: 1) { _, _ in }
            groups[0].selectCopies()
            SettingsManager.shared.update(dryRunMode: true)
            let simulated = await engine.delete(groups: groups)
            assertTrue(simulated.errors.isEmpty)
            assertEqual(try fm.contentsOfDirectory(atPath: copies.path).count, 2)
            SettingsManager.shared.update(dryRunMode: false)
            let deleted = await engine.delete(groups: groups)
            assertTrue(deleted.errors.isEmpty)
            assertEqual(try fm.contentsOfDirectory(atPath: copies.path).count, 1)
            assertTrue(fm.fileExists(atPath: groups[0].items.first { $0.isOriginal }!.url.path))

            // Ningún grupo puede autorizar borrado si falta la copia preservada.
            let remaining = groups[0].items.first { $0.isOriginal }!.url
            let another = copies.appendingPathComponent("another")
            try fm.copyItem(at: remaining, to: another)
            var missingGroups = await engine.scan(in: copies, minSizeBytes: 1) { _, _ in }
            missingGroups[0].selectCopies()
            let missingOriginal = missingGroups[0].items.first { $0.isOriginal }!
            try fm.removeItem(at: missingOriginal.url)
            let missingResult = await engine.delete(groups: missingGroups)
            assertFalse(missingResult.errors.isEmpty)
            assertEqual(try fm.contentsOfDirectory(atPath: copies.path).count, 1)
            var excluded = LumaCleanSettings.default
            excluded.whitelist = ["~/Downloads/keep"]
            let home = fm.homeDirectoryForCurrentUser
            assertTrue(SecurityGuard.excludedFromScan(home.appendingPathComponent("Downloads/keep/file"), settings: excluded))
            excluded.excludedVolumes = ["TestVolume"]
            assertTrue(SecurityGuard.excludedFromScan(URL(fileURLWithPath: "/Volumes/TestVolume/data"), settings: excluded))
            let excludedDelete = FileOperations.run([FileOperationTarget(url: protected, size: 4, snapshot: try FileSnapshot.capture(protected))], module: "Test", settings: {
                var value = LumaCleanSettings.default; value.excludedVolumes = [root.path]; return value
            }(), scope: .inside([URL(fileURLWithPath: "/tmp")]), actions: noActions)
            assertFalse(excludedDelete.errors.isEmpty)

            // Privacidad respeta simulación y el triturador rechaza hardlinks.
            let privacyURL = root.appendingPathComponent("history")
            try Data("history".utf8).write(to: privacyURL)
            let privacy = LumaPrivacyItem(browser: .chrome, title: "fixture", url: privacyURL, size: 7)
            SettingsManager.shared.update(dryRunMode: true)
            let privacyResult = await PrivacyEngine(scope: .inside([root]), isRunning: { _ in false }).clean(items: [privacy])
            assertTrue(privacyResult.errors.isEmpty)
            assertTrue(fm.fileExists(atPath: privacyURL.path))
            let fakeApp = LumaAppInfo(bundleIdentifier: "test.lumaclean.fixture", name: "LumaFixture", bundleURL: root.appendingPathComponent("Fixture.app"), version: "1", relatedFiles: [LumaAppFile(url: privacyURL, size: 7, type: .caches)])
            let simulatedUninstall = await UninstallerEngine(scope: .inside([root])).uninstall(app: fakeApp)
            assertEqual(simulatedUninstall.processesTerminated, 0)
            assertTrue(simulatedUninstall.errors.isEmpty)
            assertTrue(fm.fileExists(atPath: privacyURL.path))
            let hardlink = root.appendingPathComponent("hardlink")
            try fm.linkItem(at: privacyURL, to: hardlink)
            SettingsManager.shared.update(dryRunMode: false)
            assertFalse(FileShredderEngine().shred(url: privacyURL).success)
            assertEqual(try Data(contentsOf: hardlink), Data("history".utf8))
            print("   ✓ Operaciones reales y simuladas verificadas sin tocar archivos del usuario.")
        } catch { assertTrue(false, "Regresión de archivos: \(error)") }
    }

    static func testBootVolumeIdentityAndAPFSAliases() {
        let first = LumaDiskStats(volumeURL: URL(fileURLWithPath: "/"), volumeName: "Macintosh HD", totalBytes: 100, freeBytes: 50, usedBytes: 50)
        let refreshed = LumaDiskStats(volumeURL: URL(fileURLWithPath: "/"), volumeName: "Macintosh HD", totalBytes: 100, freeBytes: 49, usedBytes: 51)
        assertEqual(first, refreshed, "La identidad no cambia con el espacio disponible")
        assertEqual(Set([first, refreshed]).count, 1)
        assertEqual(SystemMetrics.scanRoot(for: nil), SystemMetrics.defaultScanRoot)
        assertEqual(SystemMetrics.scanRoot(for: URL(fileURLWithPath: "/")), SystemMetrics.defaultScanRoot)
        let external = URL(fileURLWithPath: "/Volumes/External")
        assertEqual(SystemMetrics.scanRoot(for: external), external)
        assertEqual(SystemMetrics.shared.getMountedVolumes().first!.id, "/")
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let dataFile = URL(fileURLWithPath: "/System/Volumes/Data" + home + "/Downloads/fixture.txt")
        assertTrue(SecurityGuard.validate(url: dataFile).isSafe)
        assertFalse(SecurityGuard.validate(url: URL(fileURLWithPath: "/System/Volumes/Data" + home + "/.ssh/id_ed25519")).isSafe)
        assertFalse(SecurityGuard.validate(url: URL(fileURLWithPath: "/System/Volumes/Data/Applications/Safari.app/Contents/file")).isSafe)
        assertFalse(SecurityGuard.validate(url: URL(fileURLWithPath: "/System/Volumes/Data/private/var/db")).isSafe)
        assertFalse(SecurityGuard.validate(url: URL(fileURLWithPath: "/System/Volumes/Data")).isSafe)
        print("   ✓ Unidad de arranque estable y salvaguardas de aliases APFS verificadas.")
    }

    static func testDiskAccessWithoutUserDatabase() {
        let home = URL(fileURLWithPath: "/Users/fixture")
        let systemReadable = DiskAccessProbe.inspect(home: home) { url, directory in
            if url.path.hasPrefix("/Users/") { throw NSError(domain: NSPOSIXErrorDomain, code: 2) }
        }
        assertEqual(systemReadable.state, .available)
        let foldersReadable = DiskAccessProbe.inspect(home: home) { url, directory in
            if !directory { throw NSError(domain: NSPOSIXErrorDomain, code: 2) }
        }
        assertEqual(foldersReadable.state, .available)
        let denied = DiskAccessProbe.inspect(home: home) { url, directory in
            if directory { throw NSError(domain: NSPOSIXErrorDomain, code: 13) }
            throw NSError(domain: NSPOSIXErrorDomain, code: 2)
        }
        assertEqual(denied.state, .partial)
        let absent = DiskAccessProbe.inspect(home: home) { _, _ in throw NSError(domain: NSPOSIXErrorDomain, code: 2) }
        assertEqual(absent.state, .unknown)
        print("   ✓ Acceso comprobado sin depender de TCC.db del usuario.")
    }

    static func testScheduleAndAlertPolicies() {
        print("🧪 Calendario, persistencia, registro reversible y alertas por episodio…")
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("LumaSchedule-" + UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        do {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: "America/Santiago")!
            let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 17, hour: 11))!
            let weekly = CleanSchedule.weekly.nextDate(after: date, calendar: calendar)!
            assertEqual(calendar.component(.weekday, from: weekly), 2)
            assertEqual(calendar.component(.hour, from: weekly), 10)
            let monthly = CleanSchedule.monthly.nextDate(after: date, calendar: calendar)!
            assertEqual(calendar.component(.day, from: monthly), 1)
            assertTrue(CleanSchedule.never.nextDate(after: date) == nil)
            var commands: [[String]] = []
            var failBootstrap = false
            let service = CleanScheduleService(directory: root, commandRunner: { args in
                commands.append(args)
                if args.first == "print" { return 113 }
                if args.first == "bootstrap" && failBootstrap { return 5 }
                return 0
            })
            let app = URL(fileURLWithPath: "/Applications/Luma Clean.app")
            try service.configure(.weekly, bundleURL: app, now: date)
            assertTrue(service.hasAgent)
            let config = CleanScheduleService.configuration(schedule: .weekly, bundleURL: app)
            assertEqual(config["ProgramArguments"] as! [String], ["/usr/bin/open", "-a", app.path, "lumaclean://scheduled-scan"])
            assertEqual((config["StartCalendarInterval"] as! [String: Int])["Weekday"], 1)
            assertFalse(config["RunAtLoad"] as! Bool)
            let next = service.nextScheduledDate!
            let notDue = try service.claimDue(.weekly, now: date)
            let due = try service.claimDue(.weekly, now: next)
            let duplicate = try service.claimDue(.weekly, now: next, triggeredByLaunchd: true)
            assertFalse(notDue)
            assertTrue(due)
            assertFalse(duplicate)
            let restored = CleanScheduleService(directory: root)
            let restoredClaim = try restored.claimDue(.weekly, now: next.addingTimeInterval(120))
            assertFalse(restoredClaim)
            let agent = root.appendingPathComponent(CleanScheduleService.label + ".plist")
            let old = try Data(contentsOf: agent)
            failBootstrap = true
            do { try service.configure(.monthly, bundleURL: app); assertTrue(false, "Debe informar el fallo de launchctl") }
            catch { assertEqual(try Data(contentsOf: agent), old) }
            failBootstrap = false
            try service.configure(.never, bundleURL: app)
            assertFalse(service.hasAgent)
            assertTrue(service.nextScheduledDate == nil)
            assertTrue(commands.contains { $0.first == "bootstrap" })
            var alerts = AlertEpisodeGate()
            assertTrue(alerts.shouldSend("ram", critical: true))
            assertTrue(alerts.shouldSend("ram", critical: true), "Un envío fallido permite reintentar")
            alerts.didSend("ram")
            assertFalse(alerts.shouldSend("ram", critical: true))
            assertFalse(alerts.shouldSend("ram", critical: false))
            assertTrue(alerts.shouldSend("ram", critical: true))
            assertTrue(alerts.shouldSend("disk", critical: true))
            print("   ✓ Programación y alertas verificadas con launchctl simulado, sin instalar agentes.")
        } catch { assertTrue(false, "Regresión del calendario: \(error)") }
    }
}
