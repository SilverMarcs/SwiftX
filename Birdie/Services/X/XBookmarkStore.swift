import Foundation
import Observation

/// One instance per active account, shared by every bookmark button and Saved.
@MainActor
@Observable
final class XBookmarkStore {
    static var shared: XBookmarkStore { XSessionStore.shared.bookmarks }

    let accountID: Int?
    let savedPosts: SavedPostsStore
    private var overrides: [Int: Bool] = [:]
    private var pendingIDs: Set<Int> = []

    init(accountID: Int?) {
        self.accountID = accountID
        savedPosts = SavedPostsStore(disk: accountID.map { SavedPostsDisk(accountID: $0) })
    }

    func isBookmarked(_ tweet: any TweetContentProtocol) -> Bool {
        if let pending = overrides[tweet.id], isPending(tweet.id) { return pending }
        if savedPosts.contains(tweet.id) { return true }
        return overrides[tweet.id] ?? tweet.isBookmarked ?? false
    }

    func isPending(_ id: Int) -> Bool { pendingIDs.contains(id) }

    func toggle(_ tweet: any TweetContentProtocol) async throws {
        guard accountID != nil, self === Self.shared else { throw XClientError.signedOut }
        let id = tweet.id
        guard !isPending(id) else { return }
        let previous = overrides[id]
        let saved = !isBookmarked(tweet)
        pendingIDs.insert(id)
        defer { pendingIDs.remove(id) }
        overrides[id] = saved
        do {
            try await XClient.shared.setBookmarked(tweetID: id, bookmarked: saved)
        } catch {
            overrides[id] = previous
            throw error
        }
        guard self === Self.shared else { return }
        await savedPosts.setSaved(tweet.savedPost, saved: saved)
    }
}
