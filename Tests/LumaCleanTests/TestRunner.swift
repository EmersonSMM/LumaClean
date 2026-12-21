import Foundation
import LumaCleanCore

func assertTrue(_ condition: @autoclosure () -> Bool, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    if !condition() {
        print("❌ FALLO en \(file):\(line): \(message)")
        exit(1)
    }
}

func assertFalse(_ condition: @autoclosure () -> Bool, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    if condition() {
        print("❌ FALLO en \(file):\(line): \(message)")
        exit(1)
    }
}

func assertEqual<T: Equatable>(_ a: T, _ b: T, _ message: String = "", file: StaticString = #file, line: UInt = #line) {
    if a != b {
        print("❌ FALLO en \(file):\(line): Esperado \(a) == \(b). \(message)")
        exit(1)
    }
}

#if !SWIFT_PACKAGE
@main
#endif
struct TestRunner {
    static func main() async {
        var isolatedDirectory: URL?
        if ProcessInfo.processInfo.environment["LUMACLEAN_DATA_DIRECTORY"] == nil {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("LumaClean-Tests-" + UUID().uuidString)
            do { try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true) }
            catch { print("No se pudo aislar la suite: \(error)"); exit(1) }
            setenv("LUMACLEAN_DATA_DIRECTORY", url.path, 1)
            isolatedDirectory = url
        }
        defer { if let isolatedDirectory { try? FileManager.default.removeItem(at: isolatedDirectory) } }
        print("==================================================")
        print("   LumaClean: Suite de Verificación de Pruebas    ")
        print("==================================================")
        
        testSecurityGuard()
        testSecurityGuardV2ExpandedBlacklist()
        testSecurityRegressions()
        testDefaultTrashSetting()
        testDuplicateSafetyInvariant()
        testDuplicateStrategiesAndFingerprint()
        await testHashSubgroupsKeepOriginal()
        testRAMOptimizerAndProcessProtection()
        testHardwareMetricsAndSensors()
        testSettingsAndWhitelist()
        testAuditLoggerAndCSV()
        testAuditSessionsAndGroupedHistory()
        testSystemMetricsAndTrash()
        testMultiVolumeDetection()
        await testFileSafetyAndScanning()
        testScheduleAndAlertPolicies()
        testDiskAccessWithoutUserDatabase()
        testBootVolumeIdentityAndAPFSAliases()
        do {
            try testEnableDisablePreservesPlistAndVerifiesState()
            try testBootstrapFailureRestoresPolicyAndReportsFailure()
            try testDryRunChangedFileAndAdminRestrictionNeverInvokeCommands()
            try testPermissionFailureIsNotTreatedAsMissingService()
            try testBootoutFailureAndFailedRollbackAreVisible()
            try testAdministratorScriptSafetyAndSyntax()
            try testAdministratorTransactionWithTemporaryCommands()
            print("   ✓ Gestión de servicios verificada con comandos simulados.")
        } catch { assertTrue(false, "Regresión de servicios: \(error)") }
        
        print("==================================================")
        print("   ✅ TODAS LAS PRUEBAS PASARON EXITOSAMENTE     ")
        print("==================================================")
    }
    
    static func testSecurityGuard() {
        print("🧪 Probando SecurityGuard y Lista Negra de Rutas...")
        
        // Rutas del sistema que deben estar bloqueadas
        let blacklisted = [
            URL(fileURLWithPath: "/System"),
            URL(fileURLWithPath: "/System/Library"),
            URL(fileURLWithPath: "/usr"),
            URL(fileURLWithPath: "/bin/zsh"),
            URL(fileURLWithPath: "/sbin/launchd"),
            URL(fileURLWithPath: "/private/var/db")
        ]
        
        for url in blacklisted {
            let (isSafe, reason) = SecurityGuard.validate(url: url)
            assertFalse(isSafe, "Ruta no bloqueada: \(url.path)")
            assertTrue(reason != nil, "Razón nula para: \(url.path)")
        }
        
        // Rutas del usuario protegidas
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let protected = [
            URL(fileURLWithPath: "\(home)/.ssh"),
            URL(fileURLWithPath: "\(home)/.zshrc"),
            URL(fileURLWithPath: "\(home)/Library/Keychains")
        ]
        
        for url in protected {
            let (isSafe, _) = SecurityGuard.validate(url: url)
            assertFalse(isSafe, "Ruta protegida no bloqueada: \(url.path)")
        }
        
        // Raíz y Home no permitidos
        assertFalse(SecurityGuard.validate(url: URL(fileURLWithPath: "/")).isSafe)
        assertFalse(SecurityGuard.validate(url: URL(fileURLWithPath: home)).isSafe)
        
        // Ruta segura válida
        let safeURL = URL(fileURLWithPath: "/tmp/lumaclean_cache_item")
        let (isSafe, _) = SecurityGuard.validate(url: safeURL)
        assertTrue(isSafe, "Ruta segura en /tmp debió ser admitida")
        
        print("   ✓ SecurityGuard validó correctamente todas las restricciones.")
    }
    
    static func testSecurityRegressions() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        for suffix in [".ssh/id_ed25519", ".gnupg/private-keys-v1.d/key", "Library/Keychains/login.keychain-db", "Library", "Library/Mobile Documents/project/file"] {
            assertFalse(SecurityGuard.validate(url: home.appendingPathComponent(suffix)).isSafe, "Debe proteger: \(suffix)")
        }
        for path in ["/Library", "/Applications", "/Applications/Safari.app/Contents/MacOS/Safari", "/Volumes"] {
            assertFalse(SecurityGuard.validate(url: URL(fileURLWithPath: path)).isSafe, "Debe proteger: \(path)")
        }
        assertTrue(SecurityGuard.validate(url: home.appendingPathComponent("Downloads/example.txt")).isSafe)
        let excluded = home.appendingPathComponent("Downloads/keep/file").path
        assertFalse(SecurityGuard.validate(url: home.appendingPathComponent("Downloads/keep"), whitelist: [excluded]).isSafe)
        assertFalse(SecurityGuard.validate(url: home.appendingPathComponent("Downloads/keep/file"), whitelist: ["keep"]).isSafe)
        assertTrue(SecurityGuard.validate(url: home.appendingPathComponent("Downloads/keeper/file"), whitelist: ["keep"]).isSafe)
        let testRoot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do {
            try FileManager.default.createDirectory(at: testRoot, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: testRoot) }
            let link = testRoot.appendingPathComponent("alias")
            try FileManager.default.createSymbolicLink(at: link, withDestinationURL: home.appendingPathComponent(".ssh"))
            assertFalse(SecurityGuard.validate(url: link.appendingPathComponent("id_ed25519")).isSafe)
        } catch { assertTrue(false, "No se pudo preparar la prueba: \(error)") }
    }

    static func testDuplicateSafetyInvariant() {
        print("🧪 Probando Invariante de Seguridad de Duplicados...")
        
        let originalItem = LumaDuplicateItem(
            url: URL(fileURLWithPath: "/tmp/original.png"),
            size: 4096,
            modificationDate: Date(timeIntervalSince1970: 1000),
            inode: 12345,
            isSelected: false,
            isOriginal: true
        )
        
        let duplicateItem = LumaDuplicateItem(
            url: URL(fileURLWithPath: "/tmp/copy.png"),
            size: 4096,
            modificationDate: Date(timeIntervalSince1970: 2000),
            inode: 12346,
            isSelected: true,
            isOriginal: false
        )
        
        let group = LumaDuplicateGroup(
            hash: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
            fileSize: 4096,
            items: [originalItem, duplicateItem]
        )
        
        // 1. El original jamás puede seleccionarse
        assertFalse(group.canSelect(item: originalItem), "El archivo original no debe ser seleccionable")
        assertFalse(originalItem.isSelected, "El original no debe estar preseleccionado")
        assertTrue(originalItem.isOriginal, "El original debe conservar su flag isOriginal")
        assertEqual(group.shortHash, "e3b0c4...52b855")
        
        // 2. Comprobar que en un grupo de 3 elementos no se pueden seleccionar los 3
        let item1 = LumaDuplicateItem(url: URL(fileURLWithPath: "/tmp/1"), size: 100, modificationDate: Date(), inode: 1, isSelected: false, isOriginal: true)
        let item2 = LumaDuplicateItem(url: URL(fileURLWithPath: "/tmp/2"), size: 100, modificationDate: Date(), inode: 2, isSelected: true, isOriginal: false)
        var item3 = LumaDuplicateItem(url: URL(fileURLWithPath: "/tmp/3"), size: 100, modificationDate: Date(), inode: 3, isSelected: false, isOriginal: false)
        
        var group3 = LumaDuplicateGroup(hash: "hash3", fileSize: 100, items: [item1, item2, item3])
        assertTrue(group3.canSelect(item: item3))
        
        item3.isSelected = true
        group3.items = [item1, item2, item3]
        assertFalse(group3.canSelect(item: item1), "No debe permitir marcar el original para eliminar todo el grupo")
        
        print("   ✓ Invariante de seguridad de duplicados verificado al 100%.")
    }
    
    static func testDuplicateStrategiesAndFingerprint() {
        print("🧪 Probando Estrategias de Selección y Huella de Contenido...")
        
        let itOld = LumaDuplicateItem(url: URL(fileURLWithPath: "/tmp/old.bin"), size: 500, modificationDate: Date(timeIntervalSince1970: 500), inode: 10, isSelected: false, isOriginal: true)
        let itNew = LumaDuplicateItem(url: URL(fileURLWithPath: "/tmp/new.bin"), size: 500, modificationDate: Date(timeIntervalSince1970: 1000), inode: 11, isSelected: true, isOriginal: false)
        
        var group = LumaDuplicateGroup(hash: "abcdef1234567890abcdef", fileSize: 500, items: [itOld, itNew])
        
        // Aplicar estrategia de conservar más reciente
        group.applyStrategy(.keepNewest)
        assertTrue(group.items[1].isOriginal, "El más reciente debe ser marcado como original")
        assertFalse(group.items[1].isSelected, "El original no debe estar seleccionado")
        assertTrue(group.items[0].isSelected, "El archivo más antiguo debe estar marcado para eliminar")
        
        // Aplicar estrategia de conservar más antiguo
        group.applyStrategy(.keepOldest)
        assertTrue(group.items[0].isOriginal, "El más antiguo debe ser marcado como original")
        assertFalse(group.items[0].isSelected, "El original no debe estar seleccionado")
        
        print("   ✓ Estrategias de sugerencia inteligente verificadas.")
    }
    
    static func testHashSubgroupsKeepOriginal() async {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do {
            try fm.createDirectory(at: root, withIntermediateDirectories: true)
            defer { try? fm.removeItem(at: root) }
            // Mismo tamaño y hash parcial; dos SHA-256 distintos.
            var first = Data(repeating: 65, count: 32768)
            var second = first
            second[8192] = 66
            for (name, data) in [("a", first), ("b", first), ("c", second), ("d", second)] {
                try data.write(to: root.appendingPathComponent(name))
            }
            first.removeAll()
            let groups = await DuplicateEngine().scan(in: root, minSizeBytes: 1) { _, _ in }
            assertEqual(groups.count, 2, "Dos grupos SHA-256 independientes")
            for group in groups {
                assertEqual(group.items.filter { $0.isOriginal }.count, 1)
                assertEqual(group.items.filter { $0.isSelected }.count, 1)
            }
        } catch { assertTrue(false, "No se pudo preparar la prueba: \(error)") }
    }

    static func testRAMOptimizerAndProcessProtection() {
        print("🧪 Probando RAMOptimizerEngine y Protección de Procesos...")
        
        let optimizer = RAMOptimizerEngine.shared
        let processes = optimizer.snapshotProcesses()
        assertTrue(!processes.isEmpty, "Debe haber procesos en ejecución")
        
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let selfInList = processes.contains { $0.id == currentPID }
        assertFalse(selfInList, "LumaClean nunca debe incluirse a sí misma como proceso a cerrar")
        
        // Comprobar que procesos críticos están marcados como protegidos
        for p in processes where p.name == "Finder" || p.name == "Dock" || p.name == "WindowServer" {
            assertTrue(p.isSystemCritical, "Proceso \(p.name) debe ser marcado como crítico del sistema")
        }
        
        // Medición de memoria residente vía proc_pidinfo
        let mem = optimizer.getProcessMemory(pid: currentPID)
        assertTrue(mem > 0, "Memoria residente de la propia app debe ser > 0")
        
        print("   ✓ Protección de procesos críticos y lectura de memoria residente verificadas.")
    }
    
    static func testHardwareMetricsAndSensors() {
        print("🧪 Probando HardwareMetricsEngine (CPU, Red, Sensores)...")
        
        let hw = HardwareMetricsEngine.shared
        let cpu = hw.getCPULoad()
        assertTrue(cpu >= 0.0 && cpu <= 100.0, "Carga CPU debe estar entre 0 y 100%")
        
        let net = hw.getNetworkSpeed()
        assertTrue(net.uploadBytesPerSec >= 0, "Velocidad de subida debe ser >= 0")
        
        _ = hw.recordSample()
        let history = hw.getHistory()
        assertTrue(!history.isEmpty, "El buffer circular debe registrar la muestra")
        assertTrue(history.count <= 60, "El buffer circular no debe exceder 60 muestras")
        
        print("   ✓ Métricas de hardware y buffer circular verificados.")
    }
    
    static func testSettingsAndWhitelist() {
        print("🧪 Probando Persistencia de Ajustes y Lista Blanca...")
        
        let manager = SettingsManager.shared
        manager.addWhitelistItem("proyecto_confidencial")
        assertTrue(manager.settings.whitelist.contains("proyecto_confidencial"))
        
        // SecurityGuard debe rechazar elementos en lista blanca
        let testURL = URL(fileURLWithPath: "/Users/test/proyecto_confidencial")
        let (isSafe, reason) = SecurityGuard.validate(url: testURL, whitelist: manager.settings.whitelist)
        assertFalse(isSafe)
        assertEqual(reason, "El elemento se encuentra en la lista blanca de exclusiones.")
        
        manager.removeWhitelistItem("proyecto_confidencial")
        assertFalse(manager.settings.whitelist.contains("proyecto_confidencial"))
        
        print("   ✓ Ajustes y Lista Blanca verificados.")
    }
    
    static func testAuditLoggerAndCSV() {
        print("🧪 Probando Logger de Auditoría Local y Exportación CSV...")
        
        let logger = AuditLogger.shared
        logger.log(
            module: "TestRunner",
            filePath: "/tmp/test_file.log",
            sizeBytes: 2048,
            action: "SimulatedDryRun",
            success: true,
            message: "Verificación de suite"
        )
        
        assertTrue(!logger.entries.isEmpty, "El logger debe contener al menos un registro")
        let entry = logger.entries.first!
        assertEqual(entry.module, "TestRunner")
        assertEqual(entry.filePath, "/tmp/test_file.log")
        assertEqual(entry.sizeBytes, 2048)
        assertEqual(entry.action, "SimulatedDryRun")
        assertTrue(entry.success)
        
        let csv = logger.exportToCSV()
        assertTrue(csv.contains("ID,Fecha,Módulo,Ruta,Tamaño(Bytes),TamañoFormateado,Acción,Éxito,Mensaje"), "El CSV debe contener cabeceras válidas")
        assertTrue(csv.contains("TestRunner"), "El CSV debe contener las filas de auditoría")
        
        print("   ✓ Logger de auditoría y exportación a CSV verificados.")
    }
    
    static func testSystemMetricsAndTrash() {
        print("🧪 Probando Métricas de Memoria, Disco y Papelera...")
        
        let metrics = SystemMetrics.shared
        let mem = metrics.getMemoryStats()
        assertTrue(mem.totalBytes > 0, "Memoria física total debe ser mayor a 0")
        assertTrue(mem.usedBytes > 0, "Memoria física usada debe ser mayor a 0")
        
        let disk = metrics.getDiskStats()
        assertTrue(disk.totalBytes > 0, "Capacidad total de disco debe ser mayor a 0")
        assertTrue(disk.freeBytes > 0, "Espacio libre en disco debe ser mayor a 0")
        
        let trashSize = metrics.getTrashSize()
        assertTrue(trashSize >= 0, "Tamaño de papelera debe ser >= 0")
        
        print("   ✓ Lectura de métricas nativas del kernel Mach, APFS y papelera verificada.")
    }
    
    static func testSecurityGuardV2ExpandedBlacklist() {
        print("🧪 Probando Salvaguardas Obligatorias V2 (Apple Apps y Carpetas Raíz)...")
        
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let rootPersonalDirs = [
            URL(fileURLWithPath: "\(home)/Documents"),
            URL(fileURLWithPath: "\(home)/Desktop"),
            URL(fileURLWithPath: "\(home)/Pictures"),
            URL(fileURLWithPath: "\(home)/Downloads")
        ]
        
        for url in rootPersonalDirs {
            let (isSafe, reason) = SecurityGuard.validate(url: url)
            assertFalse(isSafe, "Carpeta raíz personal no debe ser eliminable: \(url.path)")
            assertTrue(reason != nil)
        }
        
        // Apps protegidas del sistema
        let systemApps = [
            URL(fileURLWithPath: "/Applications/Safari.app"),
            URL(fileURLWithPath: "/System/Applications/Finder.app"),
            URL(fileURLWithPath: "/System/Applications/Mail.app")
        ]
        for url in systemApps {
            let (isSafe, reason) = SecurityGuard.validate(url: url)
            assertFalse(isSafe, "App del sistema no debe ser eliminable: \(url.path)")
            assertTrue(reason != nil)
        }
        
        print("   ✓ Salvaguardas V2 de carpetas raíz y apps de Apple verificadas al 100%.")
    }
    
    static func testDefaultTrashSetting() {
        print("🧪 Probando Papelera como Destino Predeterminado...")
        
        let defaults = LumaCleanSettings.default
        assertTrue(defaults.useTrash, "Una instalación nueva debe enviar archivos a la Papelera")
        assertTrue(defaults.confirmBeforeDelete, "Confirmación previa por defecto debe ser true")
        assertEqual(defaults.confirmThresholdGB, 5, "Umbral de confirmación debe ser 5 GB")
        
        print("   ✓ Papelera predeterminada y confirmación verificadas.")
    }
    
    static func testAuditSessionsAndGroupedHistory() {
        print("🧪 Probando Sesiones Agrupadas y Mantenimiento de Auditoría...")
        
        let logger = AuditLogger.shared
        let entry1 = AuditLogEntry(module: "Smart Scan", filePath: "/tmp/c1.tmp", sizeBytes: 1024, action: "Purga Permanente", success: true)
        let entry2 = AuditLogEntry(module: "Smart Scan", filePath: "/tmp/c2.tmp", sizeBytes: 2048, action: "Purga Permanente", success: true)
        
        logger.logSession(
            module: "Smart Scan",
            action: "Purga Inmediata",
            totalBytes: 3072,
            items: [entry1, entry2],
            errors: [],
            categoryBreakdown: ["Cachés": 3072]
        )
        
        assertTrue(!logger.sessions.isEmpty, "Debe registrarse al menos una sesión de auditoría")
        let session = logger.sessions.first!
        assertEqual(session.module, "Smart Scan")
        assertEqual(session.fileCount, 2)
        assertEqual(session.totalSizeBytes, 3072)
        assertEqual(session.categoryBreakdown["Cachés"], 3072)
        assertTrue(logger.logDatabaseSizeBytes > 0, "Tamaño de base de datos de logs debe ser > 0")
        
        print("   ✓ Sesiones estructuradas y métricas de base de datos verificadas.")
    }
    
    static func testMultiVolumeDetection() {
        print("🧪 Probando Detección de Múltiples Volúmenes de Almacenamiento...")
        
        let metrics = SystemMetrics.shared
        let volumes = metrics.getMountedVolumes()
        assertTrue(!volumes.isEmpty, "Debe detectarse al menos el volumen del sistema")
        
        let rootVol = volumes.first(where: { $0.volumeURL.path == "/" || $0.volumeURL.path.hasPrefix("/System/Volumes/Data") })
        assertTrue(rootVol != nil, "El volumen principal debe estar en la lista de volúmenes montados")
        assertTrue(rootVol!.totalBytes > 0, "Volumen raíz debe tener capacidad > 0")
        
        print("   ✓ Detección de volúmenes montados verificada.")
    }
}
