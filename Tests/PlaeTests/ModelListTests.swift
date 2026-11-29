import XCTest
@testable import PlaeKit

final class ModelListTests: XCTestCase {
    func testParseKeepsVisionModelsOnly() throws {
        let json = Data("""
        {"data":[
          {"id":"ag/vision","capabilities":{"vision":true}},
          {"id":"ds/text-only","capabilities":{"vision":false}},
          {"id":"oc/unknown"}
        ]}
        """.utf8)
        XCTAssertEqual(try ModelList.parse(json), ["ag/vision", "oc/unknown"])
    }

    func testParseInvalidJSONThrows() {
        XCTAssertThrowsError(try ModelList.parse(Data("oops".utf8)))
    }
}
