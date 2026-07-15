import XCTest
@testable import PlaeKit

final class NoTextGateTests: XCTestCase {
    func testNormalTextReleasesImmediately() {
        let gate = NoTextGate()
        XCTAssertEqual(gate.feed("สวัสดี"), "สวัสดี")
        XCTAssertEqual(gate.feed("ครับ"), "สวัสดีครับ")
        XCTAssertEqual(gate.finish(), .text("สวัสดีครับ"))
    }

    func testNoTextMarkerNeverDisplayed() {
        let gate = NoTextGate()
        XCTAssertNil(gate.feed("NO_"))
        XCTAssertNil(gate.feed("TEXT"))
        XCTAssertEqual(gate.finish(), .noText)
    }

    func testPrefixOfMarkerHeldThenReleasedWhenDiverges() {
        let gate = NoTextGate()
        XCTAssertNil(gate.feed("NO"))
        XCTAssertEqual(gate.feed("W PLAYING"), "NOW PLAYING")
    }

    func testTextLongerThanMarkerReleases() {
        let gate = NoTextGate()
        XCTAssertEqual(gate.feed("NO_TEXT พบในภาพ"), "NO_TEXT พบในภาพ")
        XCTAssertEqual(gate.finish(), .text("NO_TEXT พบในภาพ"))
    }

    func testMarkerWithSurroundingWhitespaceIsNoText() {
        let gate = NoTextGate()
        XCTAssertNil(gate.feed("NO_TEXT"))
        XCTAssertNil(gate.feed("\n"))
        XCTAssertEqual(gate.finish(), .noText)
    }

    func testEmptyStreamFinishesAsNoText() {
        let gate = NoTextGate()
        XCTAssertEqual(gate.finish(), .noText)
    }
}
