import Foundation
import Security

final class KeychainManager {
    static let shared = KeychainManager()
    private let service = "com.SilverMarcs.Birdie"

    private init() {}

    func save(key: String, data: String) throws {
        let keyData = Data(data.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: keyData,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let identity: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        let status = SecItemUpdate(identity as CFDictionary, [kSecValueData as String: keyData] as CFDictionary)
        if status == errSecItemNotFound {
            guard SecItemAdd(query as CFDictionary, nil) == errSecSuccess else { throw XClientError.credentialStorage }
        } else if status != errSecSuccess {
            throw XClientError.credentialStorage
        }
    }

    /// Returns nil only when no item exists. Any other failure, such as a locked
    /// device before first unlock, throws so callers don't mistake it for "empty".
    func load(key: String) throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: kCFBooleanTrue as Any,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var dataTypeRef: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &dataTypeRef)

        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = dataTypeRef as? Data else {
            throw XClientError.credentialStorage
        }

        return String(data: data, encoding: .utf8)
    }

    func delete(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]

        SecItemDelete(query as CFDictionary)
    }
}
