import XCTest
@testable import PlaeKit

final class SSEParserTests: XCTestCase {
    func testParsesContentDelta() {
        let line = #"data: {"choices":[{"delta":{"content":"สวัสดี"}}]}"#
        XCTAssertEqual(SSEParser.delta(fromLine: line), "สวัสดี")
    }

    func testDoneReturnsNil() {
        XCTAssertNil(SSEParser.delta(fromLine: "data: [DONE]"))
    }

    func testEmptyAndCommentLinesReturnNil() {
        XCTAssertNil(SSEParser.delta(fromLine: ""))
        XCTAssertNil(SSEParser.delta(fromLine: ": OPENROUTER PROCESSING"))
    }

    func testMalformedJSONReturnsNil() {
        XCTAssertNil(SSEParser.delta(fromLine: "data: {ไม่ใช่ json}"))
    }

    func testDeltaWithoutContentReturnsNil() {
        let line = #"data: {"choices":[{"delta":{"role":"assistant"}}]}"#
        XCTAssertNil(SSEParser.delta(fromLine: line))
    }
}
