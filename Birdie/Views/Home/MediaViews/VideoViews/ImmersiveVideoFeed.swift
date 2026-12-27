import Foundation
import SwiftMediaViewer

/// Feeds the full-screen video viewer from Saved or X's immersive timeline, one page at a time.
/// Item IDs are post IDs, which the page overlay uses for its Save button.
///
/// The viewer creates a fresh feed each time it opens, so cursors never leak between
/// presentations and nothing is fetched until the viewer asks for more.
@MainActor
final class ImmersiveVideoFeed: SMVVideoFeed {
    // The viewer exposes only IDs to its overlay. Keep each post for the life
    // of this presentation so saving a video never needs a post lookup.
    private(set) var posts: [Int: Tweet] = [:]
    private var saved: SavedPostsStore?
    private var remaining: ArraySlice<Int> = []
    private var openingRow: Int?
    private var beforeOpeningVideo: [Tweet] = []
    private let pinnedTweetID: Int
    private var cursor: String?
    private var consumedCursors = Set<String>()
    private var seenIDs: Set<Int>
    private var seenURLs: Set<URL>
    private var hasEnded = false

    init(pinnedTweetID: Int, initialVideoURL: URL?) {
        self.pinnedTweetID = pinnedTweetID
        seenIDs = [pinnedTweetID]
        seenURLs = initialVideoURL.map { [$0] } ?? []
    }

    /// Snapshot the displayed order at presentation. The viewer appends below
    /// the tapped video, so wrap once to include the rows above it as well.
    func useSavedPosts(_ ids: [Int], startingAt row: Int) {
        saved = XBookmarkStore.shared.savedPosts
        guard let position = ids.firstIndex(of: row) else { return }
        openingRow = row
        remaining = ids[position...] + ids[..<position]
    }

    func nextVideos() async throws -> [SMVVideoItem] {
        if let saved { return try await nextSavedVideos(from: saved) }
        // The viewer treats an empty batch as the end, even if X supplied another cursor.
        while !hasEnded {
            let page = try await XClient.shared.fetchImmersiveVideos(pinnedTweetID: pinnedTweetID, cursor: cursor)
            if let current = cursor { consumedCursors.insert(current) }
            if let next = page.nextCursor, !next.isEmpty, !consumedCursors.contains(next) {
                cursor = next
            } else {
                hasEnded = true
            }
            let items = page.tweets.compactMap { item(for: $0.retweetedTweet?.savedPost ?? $0) }
            if !items.isEmpty { return items }
        }
        return []
    }

    private func nextSavedVideos(from saved: SavedPostsStore) async throws -> [SMVVideoItem] {
        while !remaining.isEmpty, saved === XBookmarkStore.shared.savedPosts {
            try Task.checkCancellation()
            let batch = remaining.prefix(40)
            let rows = try await saved.read(batch.filter(saved.contains))
            guard saved === XBookmarkStore.shared.savedPosts else { return [] }
            remaining = remaining.dropFirst(batch.count)
            var items: [SMVVideoItem] = []
            for row in rows {
                // Match TweetView: original, quote, then repost. A row may
                // contain two videos. Wrap the one above the tap to the end.
                var posts = [row.retweetedTweet == nil ? row : nil,
                             row.quotedTweet?.savedPost, row.retweetedTweet?.savedPost].compactMap { $0 }
                if row.id == openingRow, let tapped = posts.firstIndex(where: { $0.id == pinnedTweetID }) {
                    beforeOpeningVideo = Array(posts.prefix(tapped))
                    posts.removeFirst(tapped + 1)
                }
                items.append(contentsOf: posts.compactMap(item(for:)))
            }
            if remaining.isEmpty {
                items.append(contentsOf: beforeOpeningVideo.compactMap(item(for:)))
            }
            if !items.isEmpty { return items }
        }
        return []
    }

    private func item(for post: Tweet) -> SMVVideoItem? {
        guard let video = post.media?.videos?.first, let url = video.playbackURL else { return nil }
        guard !seenIDs.contains(post.id), seenURLs.insert(url).inserted else { return nil }
        seenIDs.insert(post.id)
        posts[post.id] = post
        return SMVVideoItem(id: String(post.id), url: url,
                            thumbnailURL: URL(string: video.thumbnailUrl),
                            title: "Video by \(post.user.displayname)")
    }
}
