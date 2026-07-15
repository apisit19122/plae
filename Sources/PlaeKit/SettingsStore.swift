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
        let status = SecItemAdd(query as CFDictionary, nil)
        if status != errSecSuccess {
            print("บันทึกค่า \(key) ลง Keychain ไม่สำเร็จ (status \(status))")
        }
    }

    public func delete(_ key: String) {
        let status = SecItemDelete(baseQuery(key) as CFDictionary)
        if status != errSecSuccess, status != errSecItemNotFound {
            print("ลบค่า \(key) จาก Keychain ไม่สำเร็จ (status \(status))")
        }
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
