import XCTest
@testable import PlaeKit

final class PlaeInfoTests: XCTestCase {
    func testVersionIsSet() {
        XCTAssertEqual(PlaeInfo.version, "0.1.0")
    }
}
