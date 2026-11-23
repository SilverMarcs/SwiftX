import Foundation

/// Shared bookkeeping for timelines that load one page at a time.
@MainActor
struct XTimelinePagination {
    private(set) var nextCursor: String?
    /// Changes whenever a page lands. The list footer's load task is keyed on it, so it
    /// runs again after a refresh even if X repeats the same cursor.
    private(set) var pageID = UUID()
    private(set) var generation = UUID()
    private var consumedCursors = Set<String>()

    /// Starts a new first-page load. The current cursor stays until it finishes, so the
    /// list's footer doesn't change mid-refresh.
    mutating func beginRefresh() -> UUID {
        generation = UUID()
        return generation
    }

    mutating func finishFirstPage(nextCursor: String?) {
        consumedCursors = []
        self.nextCursor = nonempty(nextCursor)
        pageID = UUID()
    }

    mutating func reset() {
        generation = UUID()
        nextCursor = nil
        consumedCursors = []
    }

    mutating func advance(after cursor: String, nextCursor: String?) {
        consumedCursors.insert(cursor)
        self.nextCursor = nonempty(nextCursor).flatMap { consumedCursors.contains($0) ? nil : $0 }
        pageID = UUID()
    }

    func isCurrent(_ expectedGeneration: UUID) -> Bool {
        generation == expectedGeneration && !Task.isCancelled
    }

    static func uniqueItems<Item: Identifiable>(_ incoming: [Item], excluding existing: [Item] = []) -> [Item] {
        var seen = Set(existing.map(\.id))
        return incoming.filter { seen.insert($0.id).inserted }
    }

    private func nonempty(_ cursor: String?) -> String? {
        cursor.flatMap { $0.isEmpty ? nil : $0 }
    }
}
