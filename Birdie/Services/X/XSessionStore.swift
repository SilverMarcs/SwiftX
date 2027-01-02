import Foundation
import Observation
import WebKit

@Observable
final class XSessionStore {
    static let shared = XSessionStore()

    private var collection: XSessionCollection {
        didSet { updateBookmarks() }
    }
    private(set) var bookmarks = XBookmarkStore(accountID: nil)
    @ObservationIgnored private let defaults = UserDefaults.standard
    private(set) var isSigningOut = false
    /// Keychain couldn't be read at launch. Until a read succeeds, nothing is saved:
    /// saving the empty in-memory list would overwrite every stored account.
    @ObservationIgnored private var storageUnreadable = false

    private static let keychainKey = "x.sessions.v2"
    private static let legacyKeychainKey = "x.session.v1"
    private static let expiredAccountsKey = "x.expiredAccountIDs"

    private init() {
        do {
            collection = try Self.loadCollection()
        } catch {
            collection = XSessionCollection()
            storageUnreadable = true
        }
        normalizeCollection()
        updateBookmarks()
        Self.removeLegacyWebsiteData()
    }

    /// Retries a launch-time Keychain read that failed. Throws while it still fails.
    func reloadIfUnreadable() throws {
        guard storageUnreadable else { return }
        let loaded = try Self.loadCollection()
        storageUnreadable = false
        collection = loaded
        normalizeCollection()
    }

    private static func loadCollection() throws -> XSessionCollection {
        if let saved: XSessionCollection = try load(key: keychainKey) {
            return saved
        }
        if let legacy: XSessionRecord = try load(key: legacyKeychainKey) {
            let migrated = XSessionCollection(records: [legacy], activeAccountID: legacy.account.id)
            // Keep the original until the migration has been durably saved.
            try? save(migrated)
            return migrated
        }
        return XSessionCollection()
    }

    private func normalizeCollection() {
        for index in collection.records.indices {
            if expiredAccountIDs.contains(collection.records[index].account.id) {
                collection.records[index].credentials = nil
            }
        }
        if !collection.records.contains(where: { $0.account.id == collection.activeAccountID }) {
            collection.activeAccountID = collection.records.first?.account.id
        }
    }

    private func updateBookmarks() {
        let id = account?.id
        guard bookmarks.accountID != id else { return }
        bookmarks.savedPosts.invalidate()
        bookmarks = XBookmarkStore(accountID: id)
    }

    // Expired accounts still need the account switcher. A locked Keychain isn't an empty one.
    var needsFirstSignIn: Bool { collection.records.isEmpty && !storageUnreadable }
    var accounts: [XAccount] { collection.records.map(\.account) }
    var activeAccountID: Int? { collection.activeAccountID }
    private var activeRecord: XSessionRecord? {
        collection.records.first { $0.account.id == activeAccountID }
    }
    var account: XAccount? { isAuthenticated ? activeRecord?.account : nil }
    var credentials: XCredentials? { activeRecord?.credentials }
    var isAuthenticated: Bool { credentials?.isValid == true }
    var needsSignIn: Bool { activeRecord != nil && !isAuthenticated }

    func needsSignIn(accountID: Int) -> Bool {
        collection.records.first { $0.account.id == accountID }?.credentials?.isValid != true
    }

    func signIn(account: XAccount, credentials: XCredentials, makeActive: Bool = true) throws {
        guard !isSigningOut, credentials.isValid else { throw XClientError.signedOut }
        try reloadIfUnreadable()
        let record = XSessionRecord(account: account, credentials: credentials)
        var updated = collection
        if let index = updated.records.firstIndex(where: { $0.account.id == account.id }) {
            updated.records[index] = record
        } else {
            updated.records.append(record)
        }
        if makeActive || updated.activeAccountID == nil { updated.activeAccountID = account.id }
        try Self.save(updated)
        clearExpiration(accountID: account.id)
        collection = updated
        for key in ["x.cookieHeader", "x.authorizationBearer", "x.guestToken"] {
            KeychainManager.shared.delete(key: key)
        }
        for key in ["x.listId", "x.userAgent"] { UserDefaults.standard.removeObject(forKey: key) }
    }

    /// The local Saved library follows the account immediately. Other timelines
    /// keep their current rows until refreshed.
    func switchAccount(to accountID: Int) throws {
        try reloadIfUnreadable()
        guard !isSigningOut,
              let record = collection.records.first(where: { $0.account.id == accountID }),
              record.credentials?.isValid == true else { throw XClientError.signedOut }
        guard activeAccountID != accountID else { return }
        var updated = collection
        updated.activeAccountID = accountID
        try Self.save(updated)
        collection = updated
    }

    func removeAccount(id accountID: Int) throws {
        try reloadIfUnreadable()
        var updated = collection
        updated.records.removeAll { $0.account.id == accountID }
        let removesActiveAccount = updated.activeAccountID == accountID
        if removesActiveAccount {
            updated.activeAccountID = updated.records.first(where: { $0.credentials?.isValid == true })?.account.id
                ?? updated.records.first?.account.id
        }
        try Self.save(updated)
        clearExpiration(accountID: accountID)
        collection = updated
        SavedPostsDisk(accountID: accountID).remove()
    }

    /// Marks an account signed out after X rejected these credentials. A newer sign-in is kept.
    func expire(accountID: Int, credentials: XCredentials) {
        guard let index = collection.records.firstIndex(where: { $0.account.id == accountID }),
              collection.records[index].credentials == credentials else { return }
        // A non-secret invalidation marker also prevents reuse if Keychain saving fails.
        let expired = expiredAccountIDs.union([accountID])
        defaults.set(Array(expired), forKey: Self.expiredAccountsKey)
        collection.records[index].credentials = nil
        guard !storageUnreadable else { return }
        try? Self.save(collection)
    }

    func signOut() async {
        guard !isSigningOut, let activeAccountID else { return }
        isSigningOut = true
        defer { isSigningOut = false }
        // Keep this compatibility entry point; the Accounts screen reports removal errors.
        try? removeAccount(id: activeAccountID)
    }

    private var expiredAccountIDs: Set<Int> {
        Set(defaults.array(forKey: Self.expiredAccountsKey) as? [Int] ?? [])
    }

    private func clearExpiration(accountID: Int) {
        defaults.set(Array(expiredAccountIDs.subtracting([accountID])), forKey: Self.expiredAccountsKey)
    }

    /// Sign-in used to share one persistent web store, which would hand Add Account the
    /// active account's cookies. Each attempt now uses a throwaway store; drop the old one once.
    private static func removeLegacyWebsiteData() {
        let key = "x.removedLegacyWebsiteData"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let identifier = UUID(uuid: (0x23, 0x57, 0x32, 0x11, 0x78, 0x9a, 0x4b, 0x11, 0x83, 0x01, 0x15, 0x91, 0x42, 0xa2, 0x39, 0x61))
        // Clear rather than remove: `WKWebsiteDataStore.remove(forIdentifier:)` crashes
        // inside WebKit when called this early in launch.
        let store = WKWebsiteDataStore(forIdentifier: identifier)
        Task {
            await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
            UserDefaults.standard.set(true, forKey: key)
        }
    }

    private static func save(_ collection: XSessionCollection) throws {
        let data = try JSONEncoder().encode(collection)
        try KeychainManager.shared.save(key: keychainKey, data: String(decoding: data, as: UTF8.self))
        KeychainManager.shared.delete(key: legacyKeychainKey)
    }

    /// Throws on a Keychain error. A missing or undecodable item is nil.
    private static func load<Value: Decodable>(key: String) throws -> Value? {
        guard let saved = try KeychainManager.shared.load(key: key), let data = saved.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }
}
