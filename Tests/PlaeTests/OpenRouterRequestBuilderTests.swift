import XCTest
@testable import PlaeKit

final class OpenRouterRequestBuilderTests: XCTestCase {
    func decode(_ data: Data) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testBodyContainsModelAndStream() throws {
        let body = try OpenRouterRequestBuilder.buildBody(
            model: "google/gemini-2.5-flash", imagePNG: Data([1, 2]), targetLanguage: "ไทย")
        let json = try decode(body)
        XCTAssertEqual(json["model"] as? String, "google/gemini-2.5-flash")
        XCTAssertEqual(json["stream"] as? Bool, true)
    }

    func testMessageHasPromptAndImageDataURL() throws {
        let png = Data([0x89, 0x50])
        let body = try OpenRouterRequestBuilder.buildBody(
            model: "m", imagePNG: png, targetLanguage: "ไทย")
        let json = try decode(body)
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.count, 1)
        XCTAssertEqual(messages[0]["role"] as? String, "user")
        let content = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
        let text = try XCTUnwrap(content[0]["text"] as? String)
        XCTAssertTrue(text.contains("ไทย"))
        XCTAssertTrue(text.contains("NO_TEXT"))
        let imageURL = try XCTUnwrap(content[1]["image_url"] as? [String: Any])
        let url = try XCTUnwrap(imageURL["url"] as? String)
        XCTAssertEqual(url, "data:image/png;base64,\(png.base64EncodedString())")
    }

    func testTextBodySendsPromptAndTextAsSeparateParts() throws {
        let body = try OpenRouterRequestBuilder.buildBody(
            model: "m", text: "สวัสดี", targetLanguage: "อังกฤษ")
        let json = try decode(body)
        XCTAssertEqual(json["model"] as? String, "m")
        XCTAssertEqual(json["stream"] as? Bool, true)
        let messages = try XCTUnwrap(json["messages"] as? [[String: Any]])
        let content = try XCTUnwrap(messages[0]["content"] as? [[String: Any]])
        XCTAssertEqual(content.compactMap { $0["type"] as? String }, ["text", "text"])
        XCTAssertTrue(try XCTUnwrap(content[0]["text"] as? String).contains("อังกฤษ"))
        XCTAssertEqual(content[1]["text"] as? String, "สวัสดี")
    }
}
