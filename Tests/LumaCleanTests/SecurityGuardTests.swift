import XCTest
@testable import LumaCleanCore

final class SecurityGuardTests: IsolatedLumaTestCase {
    
    func testBlacklistedSystemPathsAreBlocked() {
        let systemURLs = [
            URL(fileURLWithPath: "/System"),
            URL(fileURLWithPath: "/System/Library"),
            URL(fileURLWithPath: "/usr/bin/python3"),
            URL(fileURLWithPath: "/bin/sh"),
            URL(fileURLWithPath: "/sbin/launchd"),
            URL(fileURLWithPath: "/private/var/db/diagnostics")
        ]
        
        for url in systemURLs {
            let (isSafe, reason) = SecurityGuard.validate(url: url)
            XCTAssertFalse(isSafe, "La ruta \(url.path) debió ser bloqueada por SecurityGuard")
            XCTAssertNotNil(reason)
        }
    }
    
    func testUserProtectedPathsAreBlocked() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let protectedURLs = [
            URL(fileURLWithPath: "\(home)/.ssh"),
            URL(fileURLWithPath: "\(home)/.ssh/id_rsa"),
            URL(fileURLWithPath: "\(home)/.zshrc"),
            URL(fileURLWithPath: "\(home)/Library/Keychains")
        ]
        
        for url in protectedURLs {
            let (isSafe, reason) = SecurityGuard.validate(url: url)
            XCTAssertFalse(isSafe, "La ruta de seguridad \(url.path) debió ser bloqueada")
            XCTAssertNotNil(reason)
        }
    }
    
    func testRootAndHomeDirectoryAreBlocked() {
        let root = URL(fileURLWithPath: "/")
        let home = FileManager.default.homeDirectoryForCurrentUser
        
        XCTAssertFalse(SecurityGuard.validate(url: root).isSafe)
        XCTAssertFalse(SecurityGuard.validate(url: home).isSafe)
    }
    
    func testWhitelistExclusion() {
        let testURL = URL(fileURLWithPath: "/tmp/my_important_project")
        let whitelist = ["my_important_project", "/Users/someone/another"]
        
        let (isSafe, reason) = SecurityGuard.validate(url: testURL, whitelist: whitelist)
        XCTAssertFalse(isSafe)
        XCTAssertEqual(reason, "El elemento se encuentra en la lista blanca de exclusiones.")
    }
    
    func testSafePathPassesValidation() {
        let safeURL = URL(fileURLWithPath: "/tmp/lumaclean_temp_test_cache")
        let (isSafe, reason) = SecurityGuard.validate(url: safeURL)
        XCTAssertTrue(isSafe)
        XCTAssertNil(reason)
    }
}
