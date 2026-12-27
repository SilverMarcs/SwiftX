import Foundation
import Observation

/// Saved and Settings share one paging position and at most one bookmark request.
@MainActor
@Observable
final class SavedPostsStore {
    private let disk: SavedPostsDisk?
    private var index = SavedPostsIndex()
    private var membership = Set<Int>()
    private var unreadable = Set<Int>()
    private var lastCursor: String?
    private var consumed = Set<String>()
    private var removedDuringRequest = Set<Int>()
    private var invalidated = false
    private var buildTask: Task<Void, Never>?

    private(set) var contentRevision = 0
    private(set) var ids: [Int] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    var isBuilding: Bool { buildTask != nil }
    var complete: Bool { index.complete }
    var started: Bool { index.started }
    var nextCursor: String? { index.nextCursor }

    init(disk: SavedPostsDisk?) {
        self.disk = disk
        do {
            if let disk {
                apply(try disk.load())
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func contains(_ id: Int) -> Bool { membership.contains(id) }

    func invalidate() {
        invalidated = true
        pause()
    }

    func read(_ ids: [Int]) async throws -> [Tweet] {
        guard let disk, !invalidated else { return [] }
        let posts = try await disk.read(ids)
        // Keep bookmark membership intact. Hide only missing or damaged payloads
        // until a page or save supplies a fresh copy.
        if posts.count != ids.count {
            unreadable.formUnion(Set(ids).subtracting(posts.map(\.id)))
            self.ids.removeAll { unreadable.contains($0) }
        }
        return posts
    }

    func setSaved(_ post: Tweet, saved: Bool) async {
        guard let disk, !invalidated else { return }
        if isLoading && !saved { removedDuringRequest.insert(post.id) }
        do {
            apply(try await disk.update(posts: saved ? [post] : [], removing: saved ? nil : post.id) {
                $0.setSaved(post.id, saved: saved)
            }, replacing: saved ? [post] : [])
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func build() {
        guard !isLoading, !isBuilding, !complete, !invalidated, disk != nil else { return }
        buildTask = Task {
            defer { buildTask = nil }
            while !complete && !Task.isCancelled {
                await fetchPage(after: nextCursor)
                if errorMessage != nil || invalidated { return }
            }
        }
    }

    func pause() { buildTask?.cancel() }

    func loadIfNeeded() async {
        guard ids.isEmpty, !complete, errorMessage == nil else { return }
        await loadNextPage()
    }

    func loadNextPage() async {
        guard !isBuilding, !complete else { return }
        await fetchPage(after: nextCursor)
    }

    /// Stop at overlap. An interrupted refresh resumes before we page further back.
    func refresh() async {
        guard !isBuilding, !isLoading else { return }
        if index.refreshCursor == nil {
            consumed.removeAll()
            await fetchPage(after: nil)
        }
        while let cursor = index.refreshCursor, !Task.isCancelled, !invalidated {
            await fetchPage(after: cursor)
            if errorMessage != nil { return }
        }
    }

    func retry() async {
        if lastCursor == nil || index.refreshCursor != nil { await refresh() }
        else { await loadNextPage() }
    }

    private func fetchPage(after cursor: String?) async {
        guard let disk, !isLoading, !invalidated, !Task.isCancelled else { return }
        lastCursor = cursor
        isLoading = true
        errorMessage = nil
        removedDuringRequest.removeAll()
        defer { isLoading = false }
        do {
            let page = try await XClient.shared.fetchBookmarks(cursor: cursor)
            guard !Task.isCancelled, !invalidated else { return }
            let posts = XTimelinePagination.uniqueItems(page.tweets).filter { !removedDuringRequest.contains($0.id) }
            let next = page.nextCursor.flatMap {
                $0.isEmpty || $0 == cursor || consumed.contains($0) ? nil : $0
            }
            apply(try await disk.update(posts: posts) {
                $0.merge(posts.map(\.id), after: cursor, next: next)
            }, replacing: posts)
            if let cursor { consumed.insert(cursor) }
        } catch {
            if !Task.isCancelled { errorMessage = error.localizedDescription }
        }
    }

    private func apply(_ updated: SavedPostsIndex, replacing posts: [Tweet] = []) {
        if posts.contains(where: { membership.contains($0.id) }) { contentRevision += 1 }
        unreadable.subtract(posts.map(\.id))
        index = updated
        let ordered = updated.ids
        membership = Set(ordered)
        ids = unreadable.isEmpty ? ordered : ordered.filter { !unreadable.contains($0) }
    }
}
