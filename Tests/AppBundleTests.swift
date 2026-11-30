import XCTest

final class AppBundleTests: XCTestCase {
    func testHostHasConfiguredProductIdentity() throws {
        let bundle = Bundle.main
        XCTAssertEqual(bundle.bundleURL.pathExtension, "app")
        let name = try XCTUnwrap(bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
        XCTAssertFalse(name.isEmpty)
        XCTAssertEqual(bundle.executableURL?.lastPathComponent, name)
        let bundleID = try XCTUnwrap(bundle.bundleIdentifier)
        XCTAssertEqual(Bundle(for: Self.self).bundleIdentifier, bundleID + ".tests")
    }
}
