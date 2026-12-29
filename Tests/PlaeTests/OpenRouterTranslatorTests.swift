import XCTest
@testable import PlaeKit

/// URLProtocol ปลอม — คืน response + body ที่กำหนดไว้ล่วงหน้า
final class StubURLProtocol: URLProtocol {
    static var statusCode = 200
    static var responseBody = Data()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let response = HTTPURLResponse(
            url: request.url!, statusCode: Self.statusCode,
            httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.responseBody)
        client?.urlProtocolDidFinishLoading(self)
    }
}

final class OpenRouterTranslatorTests: XCTestCase {
    var translator: OpenRouterTranslator!
    var settings: SettingsStore!

    override func setUp() {
        super.setUp()
        let defaults = UserDefaults(suiteName: "PlaeTranslatorTests")!
        defaults.removePersistentDomain(forName: "PlaeTranslatorTests")
        settings = SettingsStore(defaults: defaults, keychain: InMemoryKeychain())
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        translator = OpenRouterTranslator(settings: settings, session: URLSession(configuration: config))
    }

    func collect() async throws -> String {
        var result = ""
        for try await delta in translator.translate(imagePNG: Data([1]), targetLanguage: "ไทย") {
            result += delta
        }
        return result
    }

    func testStreamsDeltasFromSSE() async throws {
        settings.apiKey = "sk-or-test"
        StubURLProtocol.statusCode = 200
        StubURLProtocol.responseBody = Data("""
        data: {"choices":[{"delta":{"content":"สวัส"}}]}

        data: {"choices":[{"delta":{"content":"ดี"}}]}

        data: [DONE]

        """.utf8)
        let result = try await collect()
        XCTAssertEqual(result, "สวัสดี")
    }

    func testTextTranslationStreamsDeltasFromSSE() async throws {
        settings.apiKey = "sk-or-test"
        StubURLProtocol.statusCode = 200
        StubURLProtocol.responseBody = Data("""
        data: {"choices":[{"delta":{"content":"Hel"}}]}

        data: {"choices":[{"delta":{"content":"lo"}}]}

        data: [DONE]

        """.utf8)
        var result = ""
        for try await delta in translator.translate(text: "สวัสดี", targetLanguage: "อังกฤษ") {
            result += delta
        }
        XCTAssertEqual(result, "Hello")
    }

    func testMissingAPIKeyThrows() async {
        settings.apiKey = nil
        do {
            _ = try await collect()
            XCTFail("ต้อง throw missingAPIKey")
        } catch let error as TranslatorError {
            XCTAssertEqual(error, .missingAPIKey)
        } catch {
            XCTFail("error ผิดชนิด: \(error)")
        }
    }

    func testHTTPErrorThrows() async {
        settings.apiKey = "sk-or-test"
        StubURLProtocol.statusCode = 401
        StubURLProtocol.responseBody = Data()
        do {
            _ = try await collect()
            XCTFail("ต้อง throw httpError")
        } catch let error as TranslatorError {
            XCTAssertEqual(error, .httpError(401))
        } catch {
            XCTFail("error ผิดชนิด: \(error)")
        }
    }
}
