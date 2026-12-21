import XCTest
@testable import LumaCleanCore

final class SettingsAndAuditTests: IsolatedLumaTestCase {
    
    func testSettingsPersistenceAndWhitelist() {
        let manager = SettingsManager.shared
        
        let initialCount = manager.settings.whitelist.count
        manager.addWhitelistItem("test_excluded_folder")
        XCTAssertTrue(manager.settings.whitelist.contains("test_excluded_folder"))
        
        manager.removeWhitelistItem("test_excluded_folder")
        XCTAssertFalse(manager.settings.whitelist.contains("test_excluded_folder"))
        XCTAssertEqual(manager.settings.whitelist.count, initialCount)
    }
    
    func testAuditLoggerRecordsAndRetrievesEntries() {
        let logger = AuditLogger.shared
        let testPath = "/tmp/audit_test_file.log"
        
        logger.log(
            module: "TestModule",
            filePath: testPath,
            sizeBytes: 1048576,
            action: "SimulatedDryRun",
            success: true,
            message: "Test message"
        )
        
        guard let first = logger.entries.first else {
            XCTFail("El logger de auditoría no registró la entrada")
            return
        }
        
        XCTAssertEqual(first.filePath, testPath)
        XCTAssertEqual(first.module, "TestModule")
        XCTAssertEqual(first.sizeBytes, 1048576)
        XCTAssertEqual(first.action, "SimulatedDryRun")
        XCTAssertTrue(first.success)
    }
}
