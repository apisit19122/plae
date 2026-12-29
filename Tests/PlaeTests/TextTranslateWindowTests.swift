import AppKit
import XCTest
@testable import PlaeKit

/// Translator ปลอม — จำคำขอไว้ และให้ test คุม stream ของแต่ละคำขอเอง
private final class FakeTranslator: Translator {
    private(set) var texts: [String] = []
    private(set) var languages: [String] = []
    private(set) var streams: [AsyncThrowingStream<String, Error>.Continuation] = []

    func translate(imagePNG: Data, targetLanguage: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { $0.finish() }
    }

    func translate(text: String, targetLanguage: String) -> AsyncThrowingStream<String, Error> {
        texts.append(text)
        languages.append(targetLanguage)
        return AsyncThrowingStream { streams.append($0) }
    }
}

@MainActor
final class TextTranslateWindowTests: XCTestCase {
    private let translator = FakeTranslator()
    private lazy var controller = TextTranslateWindowController(
        translator: translator, typingDelay: .milliseconds(20))

    private func type(_ text: String) {
        controller.inputView.string = text
        controller.inputView.didChangeText()
    }

    private func waitUntil(
        _ message: String, file: StaticString = #filePath, line: UInt = #line,
        _ condition: () -> Bool
    ) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTFail("รอนานเกินไป: \(message)", file: file, line: line)
        throw CancellationError()
    }

    private func typeAndWaitForRequest(_ text: String) async throws {
        let count = translator.streams.count
        type(text)
        try await waitUntil("ส่งคำขอแปล") { translator.streams.count == count + 1 }
    }

    func testTypingStreamsEnglishTranslation() async throws {
        try await typeAndWaitForRequest("  สวัสดี\n")
        XCTAssertEqual(translator.texts, ["สวัสดี"])
        XCTAssertEqual(translator.languages, ["อังกฤษ"])

        translator.streams[0].yield("Hel")
        try await waitUntil("แสดงคำแปลบางส่วน") { controller.outputView.string == "Hel" }
        XCTAssertFalse(controller.copyButton.isEnabled)

        translator.streams[0].yield("lo")
        translator.streams[0].finish()
        try await waitUntil("แปลเสร็จ") { controller.copyButton.isEnabled }
        XCTAssertEqual(controller.outputView.string, "Hello")
    }

    func testFastTypingSendsOnlyLatestText() async throws {
        type("ส")
        type("สวัส")
        try await typeAndWaitForRequest("สวัสดี")
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(translator.texts, ["สวัสดี"])
    }

    func testClearingInputClearsOutputWithoutRequest() async throws {
        try await typeAndWaitForRequest("สวัสดี")
        translator.streams[0].yield("Hello")
        translator.streams[0].finish()
        try await waitUntil("แปลเสร็จ") { controller.copyButton.isEnabled }

        type(" \n")
        XCTAssertEqual(controller.outputView.string, "")
        XCTAssertFalse(controller.copyButton.isEnabled)
        try await Task.sleep(for: .milliseconds(60))
        XCTAssertEqual(translator.texts.count, 1)
    }

    func testLateDeltaFromOldRequestIsIgnored() async throws {
        try await typeAndWaitForRequest("แมว")
        try await typeAndWaitForRequest("หมา")
        translator.streams[0].yield("Cat")
        translator.streams[0].finish()
        translator.streams[1].yield("Dog")
        translator.streams[1].finish()
        try await waitUntil("แปลเสร็จ") { controller.copyButton.isEnabled }
        XCTAssertEqual(controller.outputView.string, "Dog")
    }

    func testErrorShowsMessageAndRetryResendsSameText() async throws {
        XCTAssertTrue(controller.retryButton.isHidden)
        try await typeAndWaitForRequest("สวัสดี")
        translator.streams[0].finish(throwing: TranslatorError.httpError(500))
        try await waitUntil("แสดงปุ่มลองใหม่") { !controller.retryButton.isHidden }
        XCTAssertTrue(controller.outputView.string.contains("HTTP 500"))
        XCTAssertFalse(controller.copyButton.isEnabled)

        controller.retryButton.performClick(nil)
        try await waitUntil("ส่งคำขอซ้ำ") { translator.streams.count == 2 }
        XCTAssertEqual(translator.texts, ["สวัสดี", "สวัสดี"])
        XCTAssertTrue(controller.retryButton.isHidden)
    }

    func testEmptyReplyShowsError() async throws {
        try await typeAndWaitForRequest("สวัสดี")
        translator.streams[0].finish()
        try await waitUntil("แสดงปุ่มลองใหม่") { !controller.retryButton.isHidden }
        XCTAssertFalse(controller.copyButton.isEnabled)
        XCTAssertTrue(controller.outputView.string.contains("ไม่ได้ส่งคำแปล"))
    }

    // แอป menu bar ไม่มีเมนู Edit มาให้ — ถ้าหายไป ⌘V จะวางในช่องข้อความไม่ได้
    func testMainMenuHasEditingShortcuts() {
        let items = AppDelegate.makeMainMenu().items.flatMap { $0.submenu?.items ?? [] }
        let shortcuts = Dictionary(
            items.filter { !$0.keyEquivalent.isEmpty }.map { ($0.keyEquivalent, $0.action) },
            uniquingKeysWith: { first, _ in first })
        XCTAssertEqual(shortcuts["v"], #selector(NSText.paste(_:)))
        XCTAssertEqual(shortcuts["c"], #selector(NSText.copy(_:)))
        XCTAssertEqual(shortcuts["x"], #selector(NSText.cut(_:)))
        XCTAssertEqual(shortcuts["a"], #selector(NSText.selectAll(_:)))
    }
}
