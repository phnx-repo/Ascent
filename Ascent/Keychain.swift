import Foundation
import Security

/// Stores the Gemini API key in the iPhone Keychain (the phone's locked password store).
/// The key is never written to the save file, backups, or the code.
enum Keychain {
    private static let service = "com.phnx.ascent"
    private static let account = "gemini-api-key"

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    static func readKey() -> String? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Saves the key (replacing any old one). Returns false if the Keychain refused.
    @discardableResult
    static func saveKey(_ key: String) -> Bool {
        deleteKey()
        var q = query
        q[kSecValueData as String] = Data(key.utf8)
        // Only readable while the phone is unlocked, and never copied to other devices.
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    static func deleteKey() {
        SecItemDelete(query as CFDictionary)
    }
}
