import Foundation
import Observation

@MainActor
@Observable
final class FeedStore {
    private(set) var tweets: [Tweet] = []
    private(set) var isLoading = false
    private(set) var isLoadingMore = false
    private(set) var hasLoaded = false
    private(set) var errorMessage: String?
    private(set) var paginationErrorMessage: String?
    var nextCursor: String? { pagination.nextCursor }
    var pageID: UUID { pagination.pageID }

    private var pagination = XTimelinePagination()
    @ObservationIgnored private var filter: FeedFilter?

    /// Switching accounts keeps the loaded feed until pull to refresh.
    func loadIfNeeded(filter: FeedFilter, isAuthenticated: Bool) async {
        guard tweets.isEmpty || self.filter != filter || !isAuthenticated else { return }
        await load(filter: filter, isAuthenticated: isAuthenticated)
    }

    /// A refresh leaves the list, footer and error rows alone until the result arrives:
    /// changing rows mid-pull makes the refresh control jump. Another feed or signing out
    /// clears the list straight away.
    func load(filter: FeedFilter, isAuthenticated: Bool) async {
        if self.filter != filter || !isAuthenticated { clear() }
        self.filter = filter
        let requestGeneration = pagination.beginRefresh()
        isLoadingMore = false
        guard isAuthenticated else { return }

        isLoading = true
        defer { if pagination.generation == requestGeneration { isLoading = false } }
        do {
            let page = try await XClient.shared.fetchFeed(filter: filter)
            guard pagination.isCurrent(requestGeneration) else { return }
            tweets = XTimelinePagination.uniqueItems(page.tweets)
            pagination.finishFirstPage(nextCursor: page.nextCursor)
            errorMessage = nil
            paginationErrorMessage = nil
            hasLoaded = true
        } catch {
            guard pagination.isCurrent(requestGeneration), !(error is CancellationError) else { return }
            errorMessage = error.localizedDescription
        }
    }

    func loadNextPage() async {
        guard !isLoading, !isLoadingMore, let filter, let cursor = nextCursor else { return }
        let requestGeneration = pagination.generation
        isLoadingMore = true
        paginationErrorMessage = nil
        defer { if pagination.generation == requestGeneration { isLoadingMore = false } }
        do {
            let page = try await XClient.shared.fetchFeed(filter: filter, cursor: cursor)
            guard pagination.isCurrent(requestGeneration) else { return }
            tweets.append(contentsOf: XTimelinePagination.uniqueItems(page.tweets, excluding: tweets))
            // A repeated cursor can otherwise make an empty or duplicate page loop forever.
            pagination.advance(after: cursor, nextCursor: page.nextCursor)
        } catch {
            guard pagination.isCurrent(requestGeneration), !(error is CancellationError) else { return }
            paginationErrorMessage = error.localizedDescription
        }
    }

    private func clear() {
        pagination.reset()
        tweets = []
        isLoading = false
        isLoadingMore = false
        hasLoaded = false
        errorMessage = nil
        paginationErrorMessage = nil
    }
}
