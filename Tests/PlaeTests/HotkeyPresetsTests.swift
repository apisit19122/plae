import XCTest
@testable import PlaeKit

final class HotkeyPresetsTests: XCTestCase {
    func testDefaultPresetIsOptCmdT() {
        let preset = HotkeyPresets.preset(id: "opt-cmd-t")
        XCTAssertEqual(preset.title, "⌥⌘T")
    }

    func testUnknownIDFallsBackToFirstPreset() {
        XCTAssertEqual(HotkeyPresets.preset(id: "ไม่มีจริง").id, "opt-cmd-t")
    }

    func testAllPresetIDsAreUnique() {
        let ids = HotkeyPresets.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
    }
}
