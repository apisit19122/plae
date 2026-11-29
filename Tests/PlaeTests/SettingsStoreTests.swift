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
        XCTAssertEqual(store.model, "ag/gemini-3.8-flash-low")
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
