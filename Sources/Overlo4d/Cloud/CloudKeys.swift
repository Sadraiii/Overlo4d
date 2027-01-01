#if APP_STORE
import Foundation
import Security

/// The account's secrets in the Keychain.
enum CloudKeys {
    private static let sessionAccount = "cloud.session"
    private static let keyService = "com.mahmud.overlo4d.sync"

    static func session() -> Data? {
        Keychain.read(sessionAccount).map { Data($0.utf8) }
    }

    static func saveSession(_ data: Data?) {
        guard let data else { return Keychain.delete(sessionAccount) }
        Keychain.save(String(decoding: data, as: UTF8.self), account: sessionAccount)
    }

    /// The encryption key travels to your other devices through iCloud Keychain, unlike everything
    /// in `Keychain`, which stays on this one.
    private static func query(_ userID: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keyService,
            kSecAttrAccount as String: userID,
            kSecAttrSynchronizable as String: true,
        ]
    }

    static func syncKey(for userID: String) -> Data? {
        var item = query(userID)
        item[kSecReturnData as String] = true
        var result: AnyObject?
        guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    static func saveSyncKey(_ key: Data, for userID: String) -> Bool {
        deleteSyncKey(for: userID)
        var item = query(userID)
        item[kSecValueData as String] = key
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    static func deleteSyncKey(for userID: String) {
        SecItemDelete(query(userID) as CFDictionary)
    }
}
#endif
