# Plae — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** แอป menu bar บน macOS — กดคีย์ลัด ลากครอบข้อความบนหน้าจอ แล้ว AI อ่าน+แปลเป็นไทย แสดง overlay ใต้บริเวณที่ครอบ

**Architecture:** Swift Package แบ่งเป็น library `PlaeKit` (logic + UI ทั้งหมด, ทดสอบได้) กับ executable `Plae` (entry point บาง ๆ) — pipeline: Hotkey → RegionSelector → ScreenCaptureKit → OpenRouter multimodal (streaming SSE) → ResultPanel

**Tech Stack:** Swift 5 language mode (toolchain 6.3), AppKit, Carbon (hotkey), ScreenCaptureKit, URLSession (SSE streaming), XCTest — **ไม่มี dependency ภายนอกเลย**

**Spec:** `docs/superpowers/specs/2026-07-15-plae-screen-translator-design.md`

## Global Constraints

- Platform: macOS 14+ (`platforms: [.macOS(.v14)]`), เครื่องจริงเป็น macOS 26
- `// swift-tools-version: 5.10` — ห้ามใช้ Swift 6 language mode
- ห้ามเพิ่ม third-party dependency
- โมเดลเริ่มต้น: `google/gemini-2.5-flash` ผ่าน OpenRouter (`https://openrouter.ai/api/v1/chat/completions`)
- ภาษาปลายทางเริ่มต้น: `ไทย`, hotkey เริ่มต้น: `⌥⌘T`
- Keychain service / bundle id: `com.oat.plae`
- ข้อความ UI และ log ที่โค้ดพิมพ์ออกมา ต้องเป็น**ภาษาไทย** (identifier/comment เป็นอังกฤษได้)
- marker "ไม่พบข้อความ" จากโมเดล: string `NO_TEXT` ตรงตัว
- ทุก task: รัน `swift build` และ `swift test` ผ่านก่อน commit

## File Structure

```
Plae/
├── Package.swift
├── Sources/
│   ├── Plae/main.swift                      # entry point บาง ๆ
│   └── PlaeKit/
│       ├── PlaeInfo.swift                   # version
│       ├── PanelPositioner.swift            # pure logic ตำแหน่ง panel
│       ├── OpenRouterRequestBuilder.swift   # pure logic สร้าง request body
│       ├── SSEParser.swift                  # pure logic parse SSE line
│       ├── NoTextGate.swift                 # pure logic กัน marker NO_TEXT โผล่บนจอ
│       ├── SettingsStore.swift              # Keychain + UserDefaults
│       ├── Translator.swift                 # protocol + error
│       ├── OpenRouterTranslator.swift       # streaming ผ่าน URLSession
│       ├── HotkeyPresets.swift              # presets คีย์ลัด (pure data)
│       ├── HotkeyManager.swift              # Carbon RegisterEventHotKey
│       ├── RegionSelector.swift             # overlay ลากครอบเต็มจอ
│       ├── ScreenCapturer.swift             # ScreenCaptureKit → PNG Data
│       ├── ResultPanel.swift                # NSPanel แสดงผล/copy/retry
│       ├── SettingsWindow.swift             # หน้าต่างตั้งค่า
│       └── AppDelegate.swift                # status item + ร้อย flow ทั้งหมด
├── Tests/PlaeTests/
│   ├── PlaeInfoTests.swift
│   ├── PanelPositionerTests.swift
│   ├── OpenRouterRequestBuilderTests.swift
│   ├── SSEParserTests.swift
│   ├── NoTextGateTests.swift
│   ├── SettingsStoreTests.swift
│   ├── OpenRouterTranslatorTests.swift
│   └── HotkeyPresetsTests.swift
├── scripts/
│   ├── Info.plist
│   └── bundle.sh                            # build release → dist/Plae.app
└── README.md
```

ลำดับ task: pure logic ก่อน (test ง่าย) → ส่วนที่แตะระบบ → ร้อยรวม → bundle

---

### Task 1: Scaffold Swift Package

**Files:**
- Create: `Package.swift`, `.gitignore`, `Sources/PlaeKit/PlaeInfo.swift`, `Sources/Plae/main.swift`, `Tests/PlaeTests/PlaeInfoTests.swift`

**Interfaces:**
- Produces: package layout ที่ task อื่นทุกตัวเพิ่มไฟล์ลงไป, module `PlaeKit` ที่ test `@testable import` ได้

- [ ] **Step 1: สร้างโครงไฟล์**

```bash
cd ~/Projects/Plae
mkdir -p Sources/Plae Sources/PlaeKit Tests/PlaeTests scripts
```

`Package.swift`:

```swift
// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Plae",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "PlaeKit"),
        .executableTarget(name: "Plae", dependencies: ["PlaeKit"]),
        .testTarget(name: "PlaeTests", dependencies: ["PlaeKit"]),
    ]
)
```

`.gitignore`:

```
.build/
dist/
.DS_Store
*.xcodeproj
.swiftpm/
```

`Sources/PlaeKit/PlaeInfo.swift`:

```swift
public enum PlaeInfo {
    public static let version = "0.1.0"
}
```

`Sources/Plae/main.swift` (ยังเป็น placeholder — Task 12 จะแก้เป็นตัวจริง):

```swift
import PlaeKit

print("Plae เวอร์ชัน \(PlaeInfo.version)")
```

- [ ] **Step 2: เขียน smoke test**

`Tests/PlaeTests/PlaeInfoTests.swift`:

```swift
import XCTest
@testable import PlaeKit

final class PlaeInfoTests: XCTestCase {
    func testVersionIsSet() {
        XCTAssertEqual(PlaeInfo.version, "0.1.0")
    }
}
```

- [ ] **Step 3: รัน build + test**

Run: `swift build && swift test`
Expected: build สำเร็จ, `Test Suite 'All tests' passed` (1 test)

- [ ] **Step 4: Commit**

```bash
git add -A && git commit -m "chore: scaffold Swift package PlaeKit + Plae"
```

---

### Task 2: PanelPositioner (pure logic)

ตำแหน่ง panel: ปกติอยู่**ใต้** selection (พิกัด AppKit origin ล่างซ้าย, y ชี้ขึ้น → ใต้ = y เล็กลง) ถ้าล้นขอบล่างให้เด้งไป**เหนือ** selection และ clamp แกน x ให้อยู่ในจอ

**Files:**
- Create: `Sources/PlaeKit/PanelPositioner.swift`
- Test: `Tests/PlaeTests/PanelPositionerTests.swift`

**Interfaces:**
- Produces: `PanelPositioner.origin(selection: CGRect, panelSize: CGSize, screenVisibleFrame: CGRect, gap: CGFloat = 8) -> CGPoint` — Task 10 (ResultPanel) เรียกใช้

- [ ] **Step 1: เขียน failing tests**

`Tests/PlaeTests/PanelPositionerTests.swift`:

```swift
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
```

- [ ] **Step 2: รันให้ fail**

Run: `swift test --filter PanelPositionerTests`
Expected: FAIL — `cannot find 'PanelPositioner' in scope`

- [ ] **Step 3: implement**

`Sources/PlaeKit/PanelPositioner.swift`:

```swift
import Foundation

public enum PanelPositioner {
    /// คืนตำแหน่ง origin ของ panel (พิกัด AppKit: origin ล่างซ้าย)
    public static func origin(
        selection: CGRect,
        panelSize: CGSize,
        screenVisibleFrame vf: CGRect,
        gap: CGFloat = 8
    ) -> CGPoint {
        var y = selection.minY - gap - panelSize.height
        if y < vf.minY {
            y = selection.maxY + gap
        }
        let x = min(max(selection.minX, vf.minX), vf.maxX - panelSize.width)
        return CGPoint(x: x, y: y)
    }
}
```

- [ ] **Step 4: รันให้ผ่าน**

Run: `swift test --filter PanelPositionerTests`
Expected: PASS (4 tests)

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: PanelPositioner จัดตำแหน่ง panel ใต้/เหนือ selection"
```

---

### Task 3: OpenRouterRequestBuilder (pure logic)

สร้าง JSON body สำหรับ OpenRouter chat/completions: ภาพ PNG เป็น data URL base64 + prompt สั่งอ่านและแปล + `stream: true`

**Files:**
- Create: `Sources/PlaeKit/OpenRouterRequestBuilder.swift`
- Test: `Tests/PlaeTests/OpenRouterRequestBuilderTests.swift`

**Interfaces:**
- Produces: `OpenRouterRequestBuilder.buildBody(model: String, imagePNG: Data, targetLanguage: String) throws -> Data` และ `OpenRouterRequestBuilder.noTextMarker: String` (= `"NO_TEXT"`) — Task 6 (OpenRouterTranslator) และ Task 5 ย่อย NoTextGate ใช้

- [ ] **Step 1: เขียน failing tests**

`Tests/PlaeTests/OpenRouterRequestBuilderTests.swift`:

```swift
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
}
```

- [ ] **Step 2: รันให้ fail**

Run: `swift test --filter OpenRouterRequestBuilderTests`
Expected: FAIL — `cannot find 'OpenRouterRequestBuilder' in scope`

- [ ] **Step 3: implement**

`Sources/PlaeKit/OpenRouterRequestBuilder.swift`:

```swift
import Foundation

public enum OpenRouterRequestBuilder {
    /// marker ที่สั่งให้โมเดลตอบเมื่อภาพไม่มีข้อความ
    public static let noTextMarker = "NO_TEXT"

    private struct Body: Encodable {
        let model: String
        let stream: Bool
        let messages: [Message]
    }
    private struct Message: Encodable {
        let role: String
        let content: [Content]
    }
    private struct Content: Encodable {
        let type: String
        var text: String?
        var imageURL: ImageURL?

        enum CodingKeys: String, CodingKey {
            case type, text
            case imageURL = "image_url"
        }
    }
    private struct ImageURL: Encodable {
        let url: String
    }

    public static func buildBody(model: String, imagePNG: Data, targetLanguage: String) throws -> Data {
        let prompt = """
        อ่านข้อความทั้งหมดในภาพนี้ แล้วแปลเป็นภาษา\(targetLanguage) \
        ตอบเฉพาะคำแปลเท่านั้น ห้ามอธิบายหรือใส่ข้อความอื่นเพิ่ม \
        ถ้าไม่พบข้อความในภาพ ให้ตอบว่า \(noTextMarker) เท่านั้น
        """
        let body = Body(model: model, stream: true, messages: [
            Message(role: "user", content: [
                Content(type: "text", text: prompt),
                Content(type: "image_url",
                        imageURL: ImageURL(url: "data:image/png;base64,\(imagePNG.base64EncodedString())")),
            ]),
        ])
        return try JSONEncoder().encode(body)
    }
}
```

- [ ] **Step 4: รันให้ผ่าน**

Run: `swift test --filter OpenRouterRequestBuilderTests`
Expected: PASS (2 tests)

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: OpenRouterRequestBuilder สร้าง request body พร้อมภาพ base64"
```

---

### Task 4: SSEParser (pure logic)

แปลงบรรทัด SSE จาก OpenRouter (`data: {...}`) เป็นข้อความ delta — บรรทัดอื่น ๆ (ว่าง, comment, `[DONE]`, JSON พัง) คืน `nil`

**Files:**
- Create: `Sources/PlaeKit/SSEParser.swift`
- Test: `Tests/PlaeTests/SSEParserTests.swift`

**Interfaces:**
- Produces: `SSEParser.delta(fromLine: String) -> String?` — Task 6 ใช้ต่อบรรทัดที่อ่านจาก stream

- [ ] **Step 1: เขียน failing tests**

`Tests/PlaeTests/SSEParserTests.swift`:

```swift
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
```

- [ ] **Step 2: รันให้ fail**

Run: `swift test --filter SSEParserTests`
Expected: FAIL — `cannot find 'SSEParser' in scope`

- [ ] **Step 3: implement**

`Sources/PlaeKit/SSEParser.swift`:

```swift
import Foundation

public enum SSEParser {
    private struct Chunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable { let content: String? }
            let delta: Delta
        }
        let choices: [Choice]
    }

    /// คืนข้อความ delta จากบรรทัด SSE หรือ nil ถ้าบรรทัดนั้นไม่มีเนื้อหา
    public static func delta(fromLine line: String) -> String? {
        guard line.hasPrefix("data: ") else { return nil }
        let payload = String(line.dropFirst(6))
        guard payload != "[DONE]", let data = payload.data(using: .utf8),
              let chunk = try? JSONDecoder().decode(Chunk.self, from: data)
        else { return nil }
        return chunk.choices.first?.delta.content
    }
}
```

- [ ] **Step 4: รันให้ผ่าน**

Run: `swift test --filter SSEParserTests`
Expected: PASS (5 tests)

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: SSEParser แปลงบรรทัด SSE เป็นข้อความ delta"
```

---

### Task 5: NoTextGate (pure logic)

กันไม่ให้ marker `NO_TEXT` โผล่บนจอระหว่าง stream: กั๊กข้อความไว้ตราบใดที่ยังเป็น prefix ของ `NO_TEXT` พอชัดว่าไม่ใช่ marker แล้วค่อยปล่อยทั้งก้อน

**Files:**
- Create: `Sources/PlaeKit/NoTextGate.swift`
- Test: `Tests/PlaeTests/NoTextGateTests.swift`

**Interfaces:**
- Consumes: `OpenRouterRequestBuilder.noTextMarker`
- Produces: class `NoTextGate` — `feed(_ delta: String) -> String?` (คืนข้อความสะสมที่ควรแสดงตอนนี้ หรือ nil ถ้ายังกั๊ก) และ `finish() -> NoTextGate.Result` (`.noText` หรือ `.text(String)`) — Task 12 (AppDelegate) ใช้

- [ ] **Step 1: เขียน failing tests**

`Tests/PlaeTests/NoTextGateTests.swift`:

```swift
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
```

- [ ] **Step 2: รันให้ fail**

Run: `swift test --filter NoTextGateTests`
Expected: FAIL — `cannot find 'NoTextGate' in scope`

- [ ] **Step 3: implement**

`Sources/PlaeKit/NoTextGate.swift`:

```swift
import Foundation

/// สะสมข้อความจาก stream และกั๊กไว้ถ้ายังแยกไม่ออกว่าเป็น marker NO_TEXT หรือคำแปลจริง
public final class NoTextGate {
    public enum Result: Equatable {
        case noText
        case text(String)
    }

    private var buffer = ""
    private let marker = OpenRouterRequestBuilder.noTextMarker

    public init() {}

    /// ป้อน delta แล้วคืนข้อความสะสมที่ควรแสดง หรือ nil ถ้ายังต้องกั๊กไว้
    public func feed(_ delta: String) -> String? {
        buffer += delta
        let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        // ยังเป็น prefix ของ marker (รวมกรณีเท่ากับ marker พอดี) → กั๊กไว้ก่อน
        if marker.hasPrefix(trimmed) { return nil }
        return buffer
    }

    public func finish() -> Result {
        let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == marker { return .noText }
        return .text(buffer)
    }
}
```

- [ ] **Step 4: รันให้ผ่าน**

Run: `swift test --filter NoTextGateTests`
Expected: PASS (6 tests)

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: NoTextGate กัน marker NO_TEXT ไม่ให้แสดงระหว่าง stream"
```

---

### Task 6: SettingsStore (Keychain + UserDefaults)

API key เก็บใน Keychain (service `com.oat.plae`) ที่เหลือเก็บ UserDefaults พร้อมค่า default — inject ทั้งคู่ได้เพื่อ test

**Files:**
- Create: `Sources/PlaeKit/SettingsStore.swift`
- Test: `Tests/PlaeTests/SettingsStoreTests.swift`

**Interfaces:**
- Produces:
  - `protocol KeychainStoring { func get(_ key: String) -> String?; func set(_ value: String, for key: String); func delete(_ key: String) }`
  - `final class KeychainStore: KeychainStoring` (ตัวจริงใช้ SecItem)
  - `final class SettingsStore` — `init(defaults: UserDefaults = .standard, keychain: KeychainStoring = KeychainStore())`, properties: `apiKey: String?`, `model: String` (default `google/gemini-2.5-flash`), `targetLanguage: String` (default `ไทย`), `hotkeyPresetID: String` (default `opt-cmd-t`)
  - Task 7, 12, 13 ใช้

- [ ] **Step 1: เขียน failing tests**

`Tests/PlaeTests/SettingsStoreTests.swift`:

```swift
import XCTest
@testable import PlaeKit

final class InMemoryKeychain: KeychainStoring {
    var storage: [String: String] = [:]
    func get(_ key: String) -> String? { storage[key] }
    func set(_ value: String, for key: String) { storage[key] = value }
    func delete(_ key: String) { storage[key] = nil }
}

final class SettingsStoreTests: XCTestCase {
    var defaults: UserDefaults!
    var keychain: InMemoryKeychain!
    var store: SettingsStore!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "PlaeTests")!
        defaults.removePersistentDomain(forName: "PlaeTests")
        keychain = InMemoryKeychain()
        store = SettingsStore(defaults: defaults, keychain: keychain)
    }

    func testDefaults() {
        XCTAssertNil(store.apiKey)
        XCTAssertEqual(store.model, "google/gemini-2.5-flash")
        XCTAssertEqual(store.targetLanguage, "ไทย")
        XCTAssertEqual(store.hotkeyPresetID, "opt-cmd-t")
    }

    func testApiKeyStoredInKeychainOnly() {
        store.apiKey = "sk-or-123"
        XCTAssertEqual(store.apiKey, "sk-or-123")
        XCTAssertEqual(keychain.storage["apiKey"], "sk-or-123")
        XCTAssertNil(defaults.string(forKey: "apiKey"))
    }

    func testSettingApiKeyNilDeletesFromKeychain() {
        store.apiKey = "sk-or-123"
        store.apiKey = nil
        XCTAssertNil(store.apiKey)
        XCTAssertNil(keychain.storage["apiKey"])
    }

    func testOverridesPersistToDefaults() {
        store.model = "anthropic/claude-haiku-4.5"
        store.targetLanguage = "อังกฤษ"
        store.hotkeyPresetID = "ctrl-cmd-t"
        let reloaded = SettingsStore(defaults: defaults, keychain: keychain)
        XCTAssertEqual(reloaded.model, "anthropic/claude-haiku-4.5")
        XCTAssertEqual(reloaded.targetLanguage, "อังกฤษ")
        XCTAssertEqual(reloaded.hotkeyPresetID, "ctrl-cmd-t")
    }
}
```

- [ ] **Step 2: รันให้ fail**

Run: `swift test --filter SettingsStoreTests`
Expected: FAIL — `cannot find type 'KeychainStoring' in scope`

- [ ] **Step 3: implement**

`Sources/PlaeKit/SettingsStore.swift`:

```swift
import Foundation
import Security

public protocol KeychainStoring {
    func get(_ key: String) -> String?
    func set(_ value: String, for key: String)
    func delete(_ key: String)
}

/// Keychain จริง — generic password ใต้ service com.oat.plae
public final class KeychainStore: KeychainStoring {
    private let service = "com.oat.plae"

    public init() {}

    private func baseQuery(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key]
    }

    public func get(_ key: String) -> String? {
        var query = baseQuery(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data
        else { return nil }
        return String(data: data, encoding: .utf8)
    }

    public func set(_ value: String, for key: String) {
        delete(key)
        var query = baseQuery(key)
        query[kSecValueData as String] = Data(value.utf8)
        SecItemAdd(query as CFDictionary, nil)
    }

    public func delete(_ key: String) {
        SecItemDelete(baseQuery(key) as CFDictionary)
    }
}

public final class SettingsStore {
    private let defaults: UserDefaults
    private let keychain: KeychainStoring
    private let apiKeyKey = "apiKey"

    public init(defaults: UserDefaults = .standard, keychain: KeychainStoring = KeychainStore()) {
        self.defaults = defaults
        self.keychain = keychain
    }

    public var apiKey: String? {
        get { keychain.get(apiKeyKey) }
        set {
            if let newValue, !newValue.isEmpty {
                keychain.set(newValue, for: apiKeyKey)
            } else {
                keychain.delete(apiKeyKey)
            }
        }
    }

    public var model: String {
        get { defaults.string(forKey: "model") ?? "google/gemini-2.5-flash" }
        set { defaults.set(newValue, forKey: "model") }
    }

    public var targetLanguage: String {
        get { defaults.string(forKey: "targetLanguage") ?? "ไทย" }
        set { defaults.set(newValue, forKey: "targetLanguage") }
    }

    public var hotkeyPresetID: String {
        get { defaults.string(forKey: "hotkeyPresetID") ?? "opt-cmd-t" }
        set { defaults.set(newValue, forKey: "hotkeyPresetID") }
    }
}
```

- [ ] **Step 4: รันให้ผ่าน**

Run: `swift test --filter SettingsStoreTests`
Expected: PASS (4 tests)

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: SettingsStore เก็บ API key ใน Keychain + ค่าตั้งใน UserDefaults"
```

---

### Task 7: Translator protocol + OpenRouterTranslator (streaming)

**Files:**
- Create: `Sources/PlaeKit/Translator.swift`, `Sources/PlaeKit/OpenRouterTranslator.swift`
- Test: `Tests/PlaeTests/OpenRouterTranslatorTests.swift`

**Interfaces:**
- Consumes: `SettingsStore` (Task 6), `OpenRouterRequestBuilder.buildBody` (Task 3), `SSEParser.delta(fromLine:)` (Task 4)
- Produces:
  - `protocol Translator { func translate(imagePNG: Data, targetLanguage: String) -> AsyncThrowingStream<String, Error> }`
  - `enum TranslatorError: LocalizedError` — cases `missingAPIKey`, `httpError(Int)` (มี `errorDescription` ภาษาไทย)
  - `final class OpenRouterTranslator: Translator` — `init(settings: SettingsStore, session: URLSession = .shared)`
  - Task 12 (AppDelegate) ใช้

- [ ] **Step 1: เขียน failing tests**

`Tests/PlaeTests/OpenRouterTranslatorTests.swift`:

```swift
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
```

- [ ] **Step 2: รันให้ fail**

Run: `swift test --filter OpenRouterTranslatorTests`
Expected: FAIL — `cannot find 'OpenRouterTranslator' in scope`

- [ ] **Step 3: implement protocol + error**

`Sources/PlaeKit/Translator.swift`:

```swift
import Foundation

public protocol Translator {
    /// ส่งภาพไปอ่าน+แปล คืน stream ของข้อความ delta
    func translate(imagePNG: Data, targetLanguage: String) -> AsyncThrowingStream<String, Error>
}

public enum TranslatorError: LocalizedError, Equatable {
    case missingAPIKey
    case httpError(Int)

    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "ยังไม่ได้ตั้งค่า API key — เปิดตั้งค่าแล้วใส่ OpenRouter API key ก่อนครับ"
        case .httpError(let code):
            return "เซิร์ฟเวอร์ตอบกลับผิดพลาด (HTTP \(code))"
        }
    }
}
```

- [ ] **Step 4: implement OpenRouterTranslator**

`Sources/PlaeKit/OpenRouterTranslator.swift`:

```swift
import Foundation

public final class OpenRouterTranslator: Translator {
    private let settings: SettingsStore
    private let session: URLSession
    private let endpoint = URL(string: "https://openrouter.ai/api/v1/chat/completions")!

    public init(settings: SettingsStore, session: URLSession = .shared) {
        self.settings = settings
        self.session = session
    }

    public func translate(imagePNG: Data, targetLanguage: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let apiKey = self.settings.apiKey, !apiKey.isEmpty else {
                        throw TranslatorError.missingAPIKey
                    }
                    var request = URLRequest(url: self.endpoint)
                    request.httpMethod = "POST"
                    request.timeoutInterval = 60
                    request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    request.httpBody = try OpenRouterRequestBuilder.buildBody(
                        model: self.settings.model, imagePNG: imagePNG, targetLanguage: targetLanguage)

                    let (bytes, response) = try await self.session.bytes(for: request)
                    let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
                    guard statusCode == 200 else {
                        throw TranslatorError.httpError(statusCode)
                    }
                    for try await line in bytes.lines {
                        if let delta = SSEParser.delta(fromLine: line) {
                            continuation.yield(delta)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
```

- [ ] **Step 5: รันให้ผ่าน**

Run: `swift test --filter OpenRouterTranslatorTests`
Expected: PASS (3 tests)

- [ ] **Step 6: รัน test ทั้งหมดกันพัง**

Run: `swift test`
Expected: PASS ทุก test

- [ ] **Step 7: Commit**

```bash
git add -A && git commit -m "feat: OpenRouterTranslator stream คำแปลผ่าน SSE"
```

---

### Task 8: HotkeyPresets + HotkeyManager

Global hotkey ผ่าน Carbon `RegisterEventHotKey` (ไม่ต้องขอสิทธิ์ Accessibility) — presets เป็น pure data ทดสอบได้ ส่วน manager ทดสอบจริงใน Task 12

**Files:**
- Create: `Sources/PlaeKit/HotkeyPresets.swift`, `Sources/PlaeKit/HotkeyManager.swift`
- Test: `Tests/PlaeTests/HotkeyPresetsTests.swift`

**Interfaces:**
- Produces:
  - `struct HotkeyPreset { let id, title: String; let keyCode: UInt32; let modifiers: UInt32 }`
  - `HotkeyPresets.all: [HotkeyPreset]`, `HotkeyPresets.preset(id: String) -> HotkeyPreset` (id ไม่รู้จัก → คืนตัวแรก = ⌥⌘T)
  - `final class HotkeyManager` — `var onPress: (() -> Void)?`, `func register(preset: HotkeyPreset)`, `func unregister()`
  - Task 12, 13 ใช้

- [ ] **Step 1: เขียน failing tests**

`Tests/PlaeTests/HotkeyPresetsTests.swift`:

```swift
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
```

- [ ] **Step 2: รันให้ fail**

Run: `swift test --filter HotkeyPresetsTests`
Expected: FAIL — `cannot find 'HotkeyPresets' in scope`

- [ ] **Step 3: implement presets**

`Sources/PlaeKit/HotkeyPresets.swift`:

```swift
import Carbon.HIToolbox

public struct HotkeyPreset: Equatable {
    public let id: String
    public let title: String
    public let keyCode: UInt32
    public let modifiers: UInt32
}

public enum HotkeyPresets {
    public static let all: [HotkeyPreset] = [
        HotkeyPreset(id: "opt-cmd-t", title: "⌥⌘T",
                     keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(optionKey | cmdKey)),
        HotkeyPreset(id: "ctrl-cmd-t", title: "⌃⌘T",
                     keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(controlKey | cmdKey)),
        HotkeyPreset(id: "opt-cmd-l", title: "⌥⌘L",
                     keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(optionKey | cmdKey)),
    ]

    public static func preset(id: String) -> HotkeyPreset {
        all.first { $0.id == id } ?? all[0]
    }
}
```

- [ ] **Step 4: implement manager**

`Sources/PlaeKit/HotkeyManager.swift`:

```swift
import Carbon.HIToolbox
import Foundation

/// ลงทะเบียน global hotkey ผ่าน Carbon — เรียก onPress บน main thread
@MainActor
public final class HotkeyManager {
    public var onPress: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    public init() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData else { return noErr }
                let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { manager.onPress?() }
                }
                return noErr
            },
            1, &eventType, selfPointer, &eventHandler)
    }

    public func register(preset: HotkeyPreset) {
        unregister()
        let hotKeyID = EventHotKeyID(signature: OSType(0x504C_4145), id: 1) // "PLAE"
        let status = RegisterEventHotKey(
            preset.keyCode, preset.modifiers, hotKeyID,
            GetApplicationEventTarget(), 0, &hotKeyRef)
        if status != noErr {
            print("ลงทะเบียนคีย์ลัด \(preset.title) ไม่สำเร็จ (status \(status))")
        }
    }

    public func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    deinit {
        unregister()
        if let eventHandler {
            RemoveEventHandler(eventHandler)
        }
    }
}
```

- [ ] **Step 5: รันให้ผ่าน + build**

Run: `swift build && swift test --filter HotkeyPresetsTests`
Expected: build สำเร็จ, PASS (3 tests)

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: HotkeyManager global hotkey ผ่าน Carbon + presets"
```

---

### Task 9: RegionSelector (overlay ลากครอบ)

หน้าต่างโปร่งเต็มจอทุกจอ ลากครอบได้เหมือน `⌘⇧4` — คืน `CGRect` พิกัด global (AppKit, origin ล่างซ้าย) หรือ `nil` เมื่อกด Esc — GUI ล้วน ทดสอบด้วยมือใน Task 12

**Files:**
- Create: `Sources/PlaeKit/RegionSelector.swift`

**Interfaces:**
- Produces: `final class RegionSelector` — `func begin(completion: @escaping (CGRect?) -> Void)` (completion ถูกเรียกครั้งเดียวบน main thread; ผู้เรียกต้องถือ strong reference ไว้จนจบ) — Task 12 ใช้

- [ ] **Step 1: implement**

`Sources/PlaeKit/RegionSelector.swift`:

```swift
import AppKit

/// หน้าต่าง overlay เต็มจอ (ทุกจอ) สำหรับลากครอบพื้นที่ — Esc ยกเลิก
@MainActor
public final class RegionSelector {
    private var windows: [SelectionWindow] = []
    private var completion: ((CGRect?) -> Void)?

    public init() {}

    public func begin(completion: @escaping (CGRect?) -> Void) {
        self.completion = completion
        windows = NSScreen.screens.map { screen in
            let window = SelectionWindow(screen: screen) { [weak self] rect in
                self?.finish(with: rect)
            }
            window.makeKeyAndOrderFront(nil)
            return window
        }
        NSApp.activate(ignoringOtherApps: true)
        NSCursor.crosshair.set()
    }

    private func finish(with rect: CGRect?) {
        guard let completion else { return }
        self.completion = nil
        windows.forEach { $0.orderOut(nil) }
        windows = []
        NSCursor.arrow.set()
        // กันกรณีลากเล็กเกินไป (คลิกเฉย ๆ) ให้ถือว่ายกเลิก
        if let rect, rect.width >= 5, rect.height >= 5 {
            completion(rect)
        } else {
            completion(nil)
        }
    }
}

private final class SelectionWindow: NSWindow {
    init(screen: NSScreen, onFinish: @escaping (CGRect?) -> Void) {
        super.init(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        contentView = SelectionView(onFinish: onFinish)
        // ให้ view รับ keyDown (Esc) ได้ทันที
        makeFirstResponder(contentView)
    }

    override var canBecomeKey: Bool { true }
}

private final class SelectionView: NSView {
    private let onFinish: (CGRect?) -> Void
    private var startPoint: CGPoint?   // พิกัดใน view
    private var currentRect: CGRect = .zero

    init(onFinish: @escaping (CGRect?) -> Void) {
        self.onFinish = onFinish
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("ไม่รองรับ init จาก coder") }

    override var acceptsFirstResponder: Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.25).setFill()
        bounds.fill()
        guard currentRect.width > 0 else { return }
        // เจาะรูบริเวณที่เลือกให้เห็นเนื้อหาจริง + ตีกรอบขาว
        currentRect.fill(using: .clear)
        NSColor.white.setStroke()
        let path = NSBezierPath(rect: currentRect)
        path.lineWidth = 1.5
        path.stroke()
    }

    override func mouseDown(with event: NSEvent) {
        startPoint = convert(event.locationInWindow, from: nil)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let startPoint else { return }
        let point = convert(event.locationInWindow, from: nil)
        currentRect = CGRect(
            x: min(startPoint.x, point.x), y: min(startPoint.y, point.y),
            width: abs(point.x - startPoint.x), height: abs(point.y - startPoint.y))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard startPoint != nil, let window else { return }
        // แปลง rect ใน view → พิกัด global ของจอ
        let rectInWindow = convert(currentRect, to: nil)
        let globalRect = window.convertToScreen(rectInWindow)
        onFinish(globalRect)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            onFinish(nil)
        }
    }
}
```

- [ ] **Step 2: build + test ทั้งหมด**

Run: `swift build && swift test`
Expected: build สำเร็จ, test เดิมผ่านครบ

- [ ] **Step 3: Commit**

```bash
git add -A && git commit -m "feat: RegionSelector overlay ลากครอบพื้นที่บนจอ"
```

---

### Task 10: ScreenCapturer (ScreenCaptureKit → PNG)

จับภาพตาม rect global ด้วย `SCScreenshotManager` (macOS 14+) — ต้องการสิทธิ์ Screen Recording; แปลงพิกัด AppKit (origin ล่างซ้าย) → พิกัด display ของ ScreenCaptureKit (origin บนซ้าย, หน่วย point)

**Files:**
- Create: `Sources/PlaeKit/ScreenCapturer.swift`

**Interfaces:**
- Produces:
  - `final class ScreenCapturer` — `func capture(globalRect: CGRect) async throws -> Data` (PNG)
  - `enum CaptureError: LocalizedError` — cases `noScreen`, `noPermission`, `encodingFailed` (มี `errorDescription` ภาษาไทย; `noPermission` ให้ Task 12 ใช้แยก flow พาไปเปิดสิทธิ์)
  - Task 12 ใช้

- [ ] **Step 1: implement**

`Sources/PlaeKit/ScreenCapturer.swift`:

```swift
import AppKit
import ScreenCaptureKit

public enum CaptureError: LocalizedError {
    case noScreen
    case noPermission
    case encodingFailed

    public var errorDescription: String? {
        switch self {
        case .noScreen:
            return "หาจอที่บริเวณที่เลือกอยู่ไม่เจอ"
        case .noPermission:
            return "Plae ยังไม่ได้รับสิทธิ์บันทึกหน้าจอ (Screen Recording)"
        case .encodingFailed:
            return "แปลงภาพเป็น PNG ไม่สำเร็จ"
        }
    }
}

@MainActor
public final class ScreenCapturer {
    public init() {}

    /// จับภาพบริเวณ rect (พิกัด global AppKit) คืนเป็น PNG data
    public func capture(globalRect: CGRect) async throws -> Data {
        guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(globalRect) }),
              let displayID = screen.deviceDescription[
                  NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        else { throw CaptureError.noScreen }

        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: true)
        } catch {
            // SCShareableContent จะ throw เมื่อไม่มีสิทธิ์ Screen Recording
            throw CaptureError.noPermission
        }
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw CaptureError.noScreen
        }

        // AppKit origin ล่างซ้าย → ScreenCaptureKit origin บนซ้าย (relative กับจอ)
        let sf = screen.frame
        let sourceRect = CGRect(
            x: globalRect.minX - sf.minX,
            y: sf.maxY - globalRect.maxY,
            width: globalRect.width,
            height: globalRect.height)

        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.sourceRect = sourceRect
        let scale = screen.backingScaleFactor
        config.width = Int(globalRect.width * scale)
        config.height = Int(globalRect.height * scale)
        config.showsCursor = false

        let cgImage = try await SCScreenshotManager.captureImage(
            contentFilter: filter, configuration: config)
        let rep = NSBitmapImageRep(cgImage: cgImage)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw CaptureError.encodingFailed
        }
        return png
    }
}
```

- [ ] **Step 2: build + test ทั้งหมด**

Run: `swift build && swift test`
Expected: build สำเร็จ, test เดิมผ่านครบ

- [ ] **Step 3: Commit**

```bash
git add -A && git commit -m "feat: ScreenCapturer จับภาพบริเวณที่เลือกด้วย ScreenCaptureKit"
```

---

### Task 11: ResultPanel (NSPanel แสดงคำแปล)

Panel ลอยแบบ HUD: แสดงสถานะ "กำลังแปล…" → ข้อความคำแปล (อัปเดตระหว่าง stream) → error พร้อมปุ่มลองใหม่ — ปิดด้วย Esc หรือคลิกนอก panel, ตำแหน่งมาจาก `PanelPositioner` (Task 2) และคำนวณใหม่ทุกครั้งที่ข้อความยาวขึ้น

**Files:**
- Create: `Sources/PlaeKit/ResultPanel.swift`

**Interfaces:**
- Consumes: `PanelPositioner.origin(selection:panelSize:screenVisibleFrame:gap:)` (Task 2)
- Produces: `final class ResultPanel: NSPanel` — `var onRetry: (() -> Void)?`, `func show(for selection: CGRect)`, `func setText(_ text: String)`, `func showInfo(_ message: String)`, `func showError(_ message: String)` — Task 12 ใช้

- [ ] **Step 1: implement**

`Sources/PlaeKit/ResultPanel.swift`:

```swift
import AppKit

/// Panel ลอยแสดงคำแปลใต้ (หรือเหนือ) บริเวณที่ครอบ
public final class ResultPanel: NSPanel {
    public var onRetry: (() -> Void)?

    private let textLabel = NSTextField(wrappingLabelWithString: "")
    private let copyButton = NSButton(title: "คัดลอก", target: nil, action: #selector(copyTranslation))
    private let retryButton = NSButton(title: "ลองใหม่", target: nil, action: #selector(retry))
    private var selectionRect: CGRect = .zero
    private var translationText = ""
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private let panelWidth: CGFloat = 360

    public init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 100),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isFloatingPanel = true
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        // AppDelegate ยังถือ reference อยู่หลัง close — ห้ามให้ AppKit release เอง
        isReleasedWhenClosed = false

        let effect = NSVisualEffectView()
        effect.material = .hudWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 10
        contentView = effect

        textLabel.font = .systemFont(ofSize: 14)
        textLabel.isSelectable = true
        effect.addSubview(textLabel)

        for button in [copyButton, retryButton] {
            button.target = self
            button.bezelStyle = .rounded
            button.controlSize = .small
            effect.addSubview(button)
        }
    }

    public override var canBecomeKey: Bool { true }

    // MARK: - สถานะ

    public func show(for selection: CGRect) {
        selectionRect = selection
        translationText = ""
        textLabel.stringValue = "กำลังแปล…"
        copyButton.isEnabled = false
        retryButton.isHidden = true
        relayout()
        makeKeyAndOrderFront(nil)
        installClickMonitors()
    }

    public func setText(_ text: String) {
        translationText = text
        textLabel.stringValue = text
        copyButton.isEnabled = true
        retryButton.isHidden = true
        relayout()
    }

    public func showInfo(_ message: String) {
        translationText = ""
        textLabel.stringValue = message
        copyButton.isEnabled = false
        retryButton.isHidden = true
        relayout()
    }

    public func showError(_ message: String) {
        translationText = ""
        textLabel.stringValue = "เกิดข้อผิดพลาด: \(message)"
        copyButton.isEnabled = false
        retryButton.isHidden = false
        relayout()
    }

    // MARK: - Layout

    private func relayout() {
        let padding: CGFloat = 14
        let buttonRowHeight: CGFloat = 26
        let textWidth = panelWidth - padding * 2
        let bounding = (textLabel.stringValue as NSString).boundingRect(
            with: NSSize(width: textWidth, height: 480),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: NSFont.systemFont(ofSize: 14)])
        let textHeight = min(max(ceil(bounding.height), 20), 480)
        let panelHeight = padding + buttonRowHeight + 10 + textHeight + padding

        textLabel.frame = NSRect(
            x: padding, y: padding + buttonRowHeight + 10, width: textWidth, height: textHeight)
        copyButton.frame = NSRect(x: padding, y: padding, width: 90, height: buttonRowHeight)
        retryButton.frame = NSRect(x: padding + 98, y: padding, width: 90, height: buttonRowHeight)

        let screen = NSScreen.screens.first { $0.frame.intersects(selectionRect) } ?? NSScreen.main
        let visibleFrame = screen?.visibleFrame ?? .zero
        let origin = PanelPositioner.origin(
            selection: selectionRect,
            panelSize: NSSize(width: panelWidth, height: panelHeight),
            screenVisibleFrame: visibleFrame)
        setFrame(NSRect(origin: origin, size: NSSize(width: panelWidth, height: panelHeight)),
                 display: true)
    }

    // MARK: - Actions

    @objc private func copyTranslation() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(translationText, forType: .string)
    }

    @objc private func retry() {
        onRetry?()
    }

    // MARK: - ปิด panel

    public override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            close()
        } else {
            super.keyDown(with: event)
        }
    }

    private func installClickMonitors() {
        // คลิกในแอปอื่น
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            self?.close()
        }
        // คลิกหน้าต่างอื่นของแอปเราเอง
        localClickMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            if let self, event.window !== self {
                self.close()
            }
            return event
        }
    }

    public override func close() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
        }
        super.close()
    }
}
```

- [ ] **Step 2: build + test ทั้งหมด**

Run: `swift build && swift test`
Expected: build สำเร็จ, test เดิมผ่านครบ

- [ ] **Step 3: Commit**

```bash
git add -A && git commit -m "feat: ResultPanel แสดงคำแปล/สถานะ/error พร้อมปุ่มคัดลอกและลองใหม่"
```

---

### Task 12: AppDelegate + main.swift (ร้อย flow ทั้งหมด — milestone รันจริงได้)

Status item บน menu bar + hotkey → RegionSelector → ScreenCapturer → OpenRouterTranslator (ผ่าน NoTextGate) → ResultPanel รวมถึง flow สิทธิ์ Screen Recording และ retry

**Files:**
- Create: `Sources/PlaeKit/AppDelegate.swift`
- Modify: `Sources/Plae/main.swift` (แทน placeholder ทั้งไฟล์)

**Interfaces:**
- Consumes: ทุกอย่างจาก Task 2–11 ตามชื่อใน Interfaces ของแต่ละ task
- Produces: `@MainActor public final class AppDelegate: NSObject, NSApplicationDelegate` — Task 13 จะมาแก้ method `openSettings()` ให้เปิดหน้าต่างตั้งค่าจริง

- [ ] **Step 1: implement AppDelegate**

`Sources/PlaeKit/AppDelegate.swift`:

```swift
import AppKit

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private let settings = SettingsStore()
    private lazy var translator: Translator = OpenRouterTranslator(settings: settings)
    private let capturer = ScreenCapturer()
    private let hotkey = HotkeyManager()
    private var regionSelector: RegionSelector?
    private var panel: ResultPanel?
    private var streamTask: Task<Void, Never>?
    private var lastCapture: Data?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        hotkey.onPress = { [weak self] in self?.startTranslation() }
        registerHotkey()
        print("Plae พร้อมใช้งาน — กด \(currentPreset().title) เพื่อแปลจากหน้าจอ")
    }

    private func currentPreset() -> HotkeyPreset {
        HotkeyPresets.preset(id: settings.hotkeyPresetID)
    }

    private func registerHotkey() {
        hotkey.register(preset: currentPreset())
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "character.bubble", accessibilityDescription: "Plae")
        let menu = NSMenu()
        menu.addItem(NSMenuItem(
            title: "แปลจากหน้าจอ (\(currentPreset().title))",
            action: #selector(menuTranslate), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "ตั้งค่า…", action: #selector(menuOpenSettings), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "ออกจาก Plae", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        for menuItem in menu.items where menuItem.action != #selector(NSApplication.terminate(_:)) {
            menuItem.target = self
        }
        item.menu = menu
        statusItem = item
    }

    @objc private func menuTranslate() { startTranslation() }
    @objc private func menuOpenSettings() { openSettings() }

    // MARK: - Flow หลัก

    private func startTranslation() {
        guard settings.apiKey?.isEmpty == false else {
            openSettings()
            return
        }
        streamTask?.cancel()
        panel?.close()
        panel = nil
        let selector = RegionSelector()
        regionSelector = selector
        selector.begin { [weak self] rect in
            guard let self else { return }
            self.regionSelector = nil
            if let rect { self.beginTranslation(of: rect) }
        }
    }

    private func beginTranslation(of rect: CGRect) {
        let panel = ResultPanel()
        panel.onRetry = { [weak self] in self?.retryLast(rect: rect) }
        panel.show(for: rect)
        self.panel = panel
        streamTask = Task { [weak self] in
            guard let self else { return }
            do {
                let png = try await self.capturer.capture(globalRect: rect)
                self.lastCapture = png
                await self.stream(png: png)
            } catch CaptureError.noPermission {
                self.panel?.close()
                self.showPermissionHelp()
            } catch {
                self.panel?.showError(error.localizedDescription)
            }
        }
    }

    private func retryLast(rect: CGRect) {
        guard let png = lastCapture else { return }
        panel?.show(for: rect)
        streamTask?.cancel()
        streamTask = Task { [weak self] in
            await self?.stream(png: png)
        }
    }

    private func stream(png: Data) async {
        let gate = NoTextGate()
        do {
            for try await delta in translator.translate(
                imagePNG: png, targetLanguage: settings.targetLanguage) {
                if let text = gate.feed(delta) {
                    panel?.setText(text)
                }
            }
            switch gate.finish() {
            case .noText:
                panel?.showInfo("ไม่พบข้อความในภาพ")
            case .text(let text):
                panel?.setText(text)
            }
        } catch is CancellationError {
            // ถูกยกเลิกเพราะเริ่มแปลรอบใหม่ — ไม่ต้องทำอะไร
        } catch {
            panel?.showError(error.localizedDescription)
        }
    }

    // MARK: - Settings / permission

    /// Task 13 จะแทนที่ด้วยหน้าต่างตั้งค่าจริง
    func openSettings() {
        let alert = NSAlert()
        alert.messageText = "ยังไม่ได้ตั้งค่า API key"
        alert.informativeText = """
        หน้าต่างตั้งค่ากำลังจะตามมาใน task ถัดไป — ระหว่างนี้ใส่ key ผ่าน Terminal:
        security add-generic-password -a apiKey -s com.oat.plae -w "sk-or-…"
        """
        alert.runModal()
    }

    private func showPermissionHelp() {
        let alert = NSAlert()
        alert.messageText = "Plae ต้องการสิทธิ์บันทึกหน้าจอ"
        alert.informativeText = """
        เปิด System Settings → Privacy & Security → Screen & System Audio Recording \
        แล้วเปิดสิทธิ์ให้ Plae (หรือ Terminal ถ้ารันผ่าน swift run) จากนั้นเปิดแอปใหม่อีกครั้ง
        """
        alert.addButton(withTitle: "เปิด System Settings")
        alert.addButton(withTitle: "ปิด")
        if alert.runModal() == .alertFirstButtonReturn,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }
}
```

- [ ] **Step 2: แทนที่ main.swift ทั้งไฟล์**

`Sources/Plae/main.swift`:

```swift
import AppKit
import PlaeKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
```

- [ ] **Step 3: build + test ทั้งหมด**

Run: `swift build && swift test`
Expected: build สำเร็จ, test ผ่านครบ

- [ ] **Step 4: ใส่ API key ชั่วคราวสำหรับทดสอบ**

```bash
security add-generic-password -a apiKey -s com.oat.plae -w "sk-or-ใส่คีย์จริง"
```

(ผู้ใช้เป็นคนรันเองพร้อม key จริงของ OpenRouter — ห้าม hardcode key ลงโค้ด/commit)

- [ ] **Step 5: ทดสอบด้วยมือ (milestone แรกที่ใช้งานได้จริง)**

Run: `swift run`
ตรวจตามนี้:
1. มี icon รูปลูกโป่งคำพูดบน menu bar, terminal พิมพ์ "Plae พร้อมใช้งาน — กด ⌥⌘T …"
2. กด `⌥⌘T` → จอมืดลงเล็กน้อย + cursor เป็น crosshair
3. รอบแรก macOS จะถามสิทธิ์ Screen Recording (ให้กับ Terminal) → อนุญาตแล้วรัน `swift run` ใหม่
4. ลากครอบข้อความภาษาอังกฤษ → panel "กำลังแปล…" ใต้บริเวณ → คำแปลไทย stream เข้ามา
5. ปุ่มคัดลอกใช้ได้ (วางใน TextEdit ตรวจ), Esc ปิด panel, คลิกที่อื่นก็ปิด
6. กด `⌥⌘T` แล้วกด Esc → ยกเลิกได้ ไม่มี panel ค้าง
7. ครอบบริเวณว่าง ๆ ไม่มีตัวอักษร → "ไม่พบข้อความในภาพ"

Expected: ครบทั้ง 7 ข้อ — ข้อไหนพังให้แก้ก่อนไปต่อ

- [ ] **Step 6: Commit**

```bash
git add -A && git commit -m "feat: AppDelegate ร้อย flow ครอบ-จับภาพ-แปล-แสดงผลครบวงจร"
```

---

### Task 13: SettingsWindow (หน้าต่างตั้งค่า)

หน้าต่างตั้งค่า: API key (ช่องลับ), model, ภาษาปลายทาง, hotkey (dropdown จาก presets) + ปุ่มบันทึก — แล้วเปลี่ยน `openSettings()` ใน AppDelegate ให้เปิดหน้าต่างนี้แทน alert

**Files:**
- Create: `Sources/PlaeKit/SettingsWindow.swift`
- Modify: `Sources/PlaeKit/AppDelegate.swift` (method `openSettings()` + property ใหม่)

**Interfaces:**
- Consumes: `SettingsStore` (Task 6), `HotkeyPresets` (Task 8)
- Produces: `final class SettingsWindowController` — `init(settings: SettingsStore)`, `var onSaved: (() -> Void)?`, `func show()`

- [ ] **Step 1: implement SettingsWindowController**

`Sources/PlaeKit/SettingsWindow.swift`:

```swift
import AppKit

/// หน้าต่างตั้งค่า Plae — API key, model, ภาษาปลายทาง, hotkey
public final class SettingsWindowController: NSWindowController {
    public var onSaved: (() -> Void)?

    private let settings: SettingsStore
    private let apiKeyField = NSSecureTextField()
    private let modelField = NSTextField()
    private let languageField = NSTextField()
    private let hotkeyPopup = NSPopUpButton()

    public init(settings: SettingsStore) {
        self.settings = settings
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 210),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "ตั้งค่า Plae"
        window.level = .floating
        window.isReleasedWhenClosed = false
        super.init(window: window)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("ไม่รองรับ init จาก coder") }

    private func buildUI() {
        guard let content = window?.contentView else { return }
        addRow(to: content, label: "OpenRouter API key", field: apiKeyField, y: 160)
        addRow(to: content, label: "โมเดล", field: modelField, y: 120)
        addRow(to: content, label: "ภาษาปลายทาง", field: languageField, y: 80)
        addRow(to: content, label: "คีย์ลัด", field: hotkeyPopup, y: 40)
        hotkeyPopup.addItems(withTitles: HotkeyPresets.all.map(\.title))

        let saveButton = NSButton(title: "บันทึก", target: self, action: #selector(save))
        saveButton.bezelStyle = .rounded
        saveButton.keyEquivalent = "\r"
        saveButton.frame = NSRect(x: 340, y: 8, width: 84, height: 26)
        content.addSubview(saveButton)
    }

    private func addRow(to content: NSView, label: String, field: NSView, y: CGFloat) {
        let labelField = NSTextField(labelWithString: label)
        labelField.alignment = .right
        labelField.frame = NSRect(x: 16, y: y + 3, width: 140, height: 20)
        content.addSubview(labelField)
        field.frame = NSRect(x: 164, y: y, width: 260, height: 26)
        content.addSubview(field)
    }

    public func show() {
        apiKeyField.stringValue = settings.apiKey ?? ""
        modelField.stringValue = settings.model
        languageField.stringValue = settings.targetLanguage
        let index = HotkeyPresets.all.firstIndex { $0.id == settings.hotkeyPresetID } ?? 0
        hotkeyPopup.selectItem(at: index)
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func save() {
        settings.apiKey = apiKeyField.stringValue
        if !modelField.stringValue.isEmpty {
            settings.model = modelField.stringValue
        }
        if !languageField.stringValue.isEmpty {
            settings.targetLanguage = languageField.stringValue
        }
        let index = max(hotkeyPopup.indexOfSelectedItem, 0)
        settings.hotkeyPresetID = HotkeyPresets.all[index].id
        onSaved?()
        window?.close()
    }
}
```

- [ ] **Step 2: ต่อเข้า AppDelegate**

ใน `Sources/PlaeKit/AppDelegate.swift`:

เพิ่ม property (ใต้ `private var lastCapture: Data?`):

```swift
    private lazy var settingsWindow: SettingsWindowController = {
        let controller = SettingsWindowController(settings: settings)
        controller.onSaved = { [weak self] in
            self?.registerHotkey()
            self?.rebuildStatusMenu()
        }
        return controller
    }()
```

แทนที่ method `openSettings()` เดิม (ตัด alert placeholder ทิ้ง) ด้วย:

```swift
    func openSettings() {
        settingsWindow.show()
    }
```

แล้ว refactor `setupStatusItem()` ให้สร้างเมนูใหม่ได้ (ชื่อเมนูโชว์ hotkey ปัจจุบัน) — แยกส่วนสร้างเมนูออกมา:

```swift
    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "character.bubble", accessibilityDescription: "Plae")
        statusItem = item
        rebuildStatusMenu()
    }

    private func rebuildStatusMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(
            title: "แปลจากหน้าจอ (\(currentPreset().title))",
            action: #selector(menuTranslate), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "ตั้งค่า…", action: #selector(menuOpenSettings), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(
            title: "ออกจาก Plae", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        for menuItem in menu.items where menuItem.action != #selector(NSApplication.terminate(_:)) {
            menuItem.target = self
        }
        statusItem?.menu = menu
    }
```

- [ ] **Step 3: build + test ทั้งหมด**

Run: `swift build && swift test`
Expected: build สำเร็จ, test ผ่านครบ

- [ ] **Step 4: ทดสอบด้วยมือ**

Run: `swift run`
1. เมนู "ตั้งค่า…" เปิดหน้าต่าง ค่าปัจจุบันถูกเติมครบทุกช่อง
2. เปลี่ยน hotkey เป็น ⌃⌘T แล้วบันทึก → กด ⌃⌘T ใช้ได้, ⌥⌘T ไม่ทำงานแล้ว, ชื่อเมนูอัปเดต
3. ลบ API key ในช่องแล้วบันทึก → กด hotkey → หน้าต่างตั้งค่าเปิดเอง (ไม่ crash)
4. ใส่ key คืน → แปลได้ปกติ

Expected: ครบทั้ง 4 ข้อ

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: หน้าต่างตั้งค่า API key/โมเดล/ภาษา/hotkey"
```

---

### Task 14: Bundle เป็น .app + README + E2E checklist

**Files:**
- Create: `scripts/Info.plist`, `scripts/bundle.sh`, `README.md`

**Interfaces:**
- Consumes: executable `Plae` จาก `swift build -c release`
- Produces: `dist/Plae.app` (ad-hoc signed — สิทธิ์ Screen Recording จำแอปได้ถาวร)

- [ ] **Step 1: สร้าง Info.plist**

`scripts/Info.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>com.oat.plae</string>
    <key>CFBundleName</key><string>Plae</string>
    <key>CFBundleDisplayName</key><string>Plae</string>
    <key>CFBundleExecutable</key><string>Plae</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
```

- [ ] **Step 2: สร้าง bundle.sh**

`scripts/bundle.sh`:

```bash
#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release

APP="dist/Plae.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/Plae "$APP/Contents/MacOS/Plae"
cp scripts/Info.plist "$APP/Contents/Info.plist"

# ad-hoc sign เพื่อให้ TCC จำสิทธิ์ Screen Recording ของแอปได้
codesign --force --sign - "$APP"

echo "สร้างเสร็จ: $APP"
echo "เปิดด้วย: open $APP  หรือย้ายไป /Applications"
```

```bash
chmod +x scripts/bundle.sh
```

- [ ] **Step 3: เขียน README.md**

`README.md`:

````markdown
# Plae — แปลภาษาจากหน้าจอ (macOS)

กดคีย์ลัด → ลากครอบข้อความบนหน้าจอ → AI อ่าน+แปลเป็นไทย แสดงผลใต้บริเวณที่ครอบทันที

## ใช้งาน

| ปุ่ม | ทำอะไร |
|---|---|
| `⌥⌘T` (ค่าเริ่มต้น) | เริ่มครอบพื้นที่เพื่อแปล |
| ลากเมาส์ | เลือกบริเวณข้อความ |
| `Esc` | ยกเลิกการครอบ / ปิด panel |
| คลิกนอก panel | ปิด panel |

ตั้งค่า API key (OpenRouter), โมเดล, ภาษาปลายทาง, คีย์ลัด ได้จาก icon บน menu bar → ตั้งค่า…

## ติดตั้ง

```bash
./scripts/bundle.sh
mv dist/Plae.app /Applications/
open /Applications/Plae.app
```

รอบแรก macOS จะขอสิทธิ์ **Screen Recording** — เปิดให้แล้วเปิดแอปใหม่หนึ่งครั้ง

## พัฒนา

```bash
swift build        # build
swift test         # unit tests
swift run          # รันแบบ dev (สิทธิ์ Screen Recording จะถูกขอในนามของ Terminal)
```

โครงสร้าง: logic ทั้งหมดอยู่ใน `Sources/PlaeKit/` (มี unit test ใน `Tests/PlaeTests/`), ส่วน `Sources/Plae/main.swift` เป็นแค่ entry point

Spec และ plan อยู่ที่ `docs/superpowers/`
````

- [ ] **Step 4: รัน bundle + E2E checklist สุดท้าย**

```bash
./scripts/bundle.sh && open dist/Plae.app
```

ตรวจครบทุกข้อ:
1. icon ขึ้นบน menu bar, ไม่มี icon ใน Dock
2. รอบแรก: ขอสิทธิ์ Screen Recording ในนาม **Plae** → เปิดสิทธิ์ → เปิดแอปใหม่
3. ตั้งค่า → ใส่ OpenRouter API key → บันทึก
4. `⌥⌘T` ครอบข้อความอังกฤษ → คำแปลไทย stream ใต้บริเวณ
5. ครอบข้อความภาษาอื่น (เช่น ญี่ปุ่น จากเว็บ) → แปลไทยได้ (auto-detect)
6. ครอบชิดขอบล่างจอ → panel ขึ้น**เหนือ**บริเวณแทน
7. ปิด Wi-Fi แล้วลองแปล → error + ปุ่มลองใหม่ → เปิด Wi-Fi กดลองใหม่ → ได้คำแปล (ใช้ภาพเดิม)
8. จอที่สอง (ถ้ามี): ครอบบนจอนั้นได้ถูกตำแหน่ง

Expected: ครบทั้ง 8 ข้อ

- [ ] **Step 5: Commit**

```bash
git add -A && git commit -m "feat: bundle script + Info.plist + README"
```

---

## เสร็จแล้วได้อะไร

`dist/Plae.app` — แอป menu bar ครบวงจร: ครอบ → จับภาพ → แปลผ่าน OpenRouter (stream) → overlay พร้อมตั้งค่าได้ และมี unit test ครอบ logic ทุกส่วนที่ไม่ใช่ GUI






