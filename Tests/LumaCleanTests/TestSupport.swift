import XCTest
import Foundation

private final class TestStorage: NSObject, XCTestObservation {
    static let shared = TestStorage()
    private var directory: URL?
    func prepare() {
        guard directory == nil else { return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("LumaClean-XCTest-" + UUID().uuidString)
        try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        setenv("LUMACLEAN_DATA_DIRECTORY", url.path, 1)
        directory = url
        XCTestObservationCenter.shared.addTestObserver(self)
    }
    func testBundleDidFinish(_ testBundle: Bundle) {
        if let directory { try? FileManager.default.removeItem(at: directory) }
    }
}
class IsolatedLumaTestCase: XCTestCase {
    override class func setUp() { super.setUp(); TestStorage.shared.prepare() }
}
final class CoreRegressionSuite: IsolatedLumaTestCase {
    func testCoreRegressionRunner() async { await TestRunner.main() }
}
