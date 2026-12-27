import Foundation

/// The order and paging position are small enough to read without decoding any posts.
nonisolated struct SavedPostsIndex: Codable {
    private var local: [Int] = []
    private var history: [Int] = []
    private(set) var started = false
    private var olderCursor: String?

    // A refresh can span multiple pages before it meets the previously indexed history.
    // Keep its position separate so it never discards the older backfill cursor.
    private var newer: [Int] = []
    private(set) var refreshCursor: String?

    var ids: [Int] { local + newer + history }
    var nextCursor: String? { refreshCursor ?? olderCursor }
    var complete: Bool { started && nextCursor == nil }

    mutating func setSaved(_ id: Int, saved: Bool) {
        local.removeAll { $0 == id }
        newer.removeAll { $0 == id }
        history.removeAll { $0 == id }
        if saved { local.insert(id, at: 0) }
    }

    /// Only server-confirmed history establishes overlap. A recent save in Birdie
    /// isn't evidence that we've already fetched the posts immediately below it.
    mutating func merge(_ incoming: [Int], after cursor: String?, next: String?) {
        let page = Set(incoming)
        local.removeAll { page.contains($0) }
        if (cursor == nil && started) || refreshCursor != nil {
            // The last known post may have been unsaved. Its page boundary
            // still tells us where to resume the older backfill.
            let reachedHistory = next == olderCursor || history.contains(where: page.contains)
            let previous = Set(newer)
            newer.append(contentsOf: incoming.filter { !previous.contains($0) })
            refreshCursor = reachedHistory ? nil : next
            if refreshCursor == nil {
                let seen = Set(newer)
                history = newer + history.filter { !seen.contains($0) }
                newer = []
                if next == nil { olderCursor = nil }
            }
        } else {
            let seen = Set(history)
            history.append(contentsOf: incoming.filter { !seen.contains($0) })
            olderCursor = next
        }
        started = true
    }
}
