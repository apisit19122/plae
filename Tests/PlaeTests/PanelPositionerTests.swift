import XCTest
@testable import PlaeKit

final class PanelPositionerTests: XCTestCase {
    let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let panelSize = CGSize(width: 320, height: 120)

    func testPanelGoesBelowSelection() {
        let origin = PanelPositioner.origin(
            selection: CGRect(x: 100, y: 500, width: 200, height: 50),
            panelSize: panelSize, screenVisibleFrame: screen)
        XCTAssertEqual(origin, CGPoint(x: 100, y: 372)) // 500 - 8 - 120
    }

    func testPanelFlipsAboveWhenNoRoomBelow() {
        let origin = PanelPositioner.origin(
            selection: CGRect(x: 100, y: 100, width: 200, height: 50),
            panelSize: panelSize, screenVisibleFrame: screen)
        XCTAssertEqual(origin, CGPoint(x: 100, y: 158)) // maxY 150 + 8
    }

    func testXClampedToRightEdge() {
        let origin = PanelPositioner.origin(
            selection: CGRect(x: 1300, y: 500, width: 100, height: 50),
            panelSize: panelSize, screenVisibleFrame: screen)
        XCTAssertEqual(origin.x, 1120) // 1440 - 320
    }

    func testXClampedToLeftEdge() {
        let shifted = CGRect(x: 50, y: 0, width: 1390, height: 900)
        let origin = PanelPositioner.origin(
            selection: CGRect(x: 20, y: 500, width: 100, height: 50),
            panelSize: panelSize, screenVisibleFrame: shifted)
        XCTAssertEqual(origin.x, 50)
    }
}
