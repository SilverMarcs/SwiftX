import Foundation
import Observation

@Observable
final class SearchStore {
    var query = ""
    var scope: SearchScope = .tweets
    private(set) var submittedQuery = ""
    private(set) var tweets: [Tweet] = []
    private(set) var users: [User] = []
    private var loadingScopes: Set<SearchScope> = []
    private var loadingMoreScopes: Set<SearchScope> = []
    private var errors: [SearchScope: String] = [:]
    private var paginationErrors: [SearchScope: String] = [:]
    /// Each scope pages on its own. Emptied for a new query, which also drops pages still loading.
    private var paginations: [SearchScope: XTimelinePagination] = [:]

    var isLoading: Bool { loadingScopes.contains(scope) }
    var hasSearched: Bool { !submittedQuery.isEmpty }
    var errorMessage: String? { errors[scope] }
    var paginationErrorMessage: String? { paginationErrors[scope] }
    var nextCursor: String? { paginations[scope]?.nextCursor }
    var pageID: UUID? { paginations[scope]?.pageID }
    var isEmpty: Bool {
        switch scope {
        case .tweets: tweets.isEmpty
        case .users: users.isEmpty
        }
    }

    private func clearResults() {
        submittedQuery = ""
        tweets = []
        users = []
        errors = [:]
        paginationErrors = [:]
        paginations = [:]
        loadingScopes = []
        loadingMoreScopes = []
    }

    func clear() {
        query = ""
        clearResults()
    }

    func submit() async {
        let searchQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard XSessionStore.shared.isAuthenticated, !searchQuery.isEmpty else { return }

        // A new query replaces one still loading; its late results are ignored.
        if submittedQuery != searchQuery {
            clearResults()
            submittedQuery = searchQuery
        }
        await search(query: searchQuery)
    }

    func loadIfNeeded() async {
        guard isEmpty, !submittedQuery.isEmpty else { return }
        await search(query: submittedQuery)
    }

    /// Loads the first page. The results stay until it finishes, so pull to refresh doesn't jump.
    private func search(query searchQuery: String) async {
        let session = XSessionStore.shared
        let searchScope = scope
        guard session.isAuthenticated, !loadingScopes.contains(searchScope) else { return }
        let requestGeneration = paginations[searchScope, default: XTimelinePagination()].beginRefresh()
        loadingScopes.insert(searchScope)
        loadingMoreScopes.remove(searchScope)
        errors[searchScope] = nil
        defer { if paginations[searchScope]?.generation == requestGeneration { loadingScopes.remove(searchScope) } }

        do {
            switch searchScope {
            case .tweets:
                let page = try await XClient.shared.searchTweets(query: searchQuery)
                guard paginations[searchScope]?.generation == requestGeneration else { return }
                tweets = XTimelinePagination.uniqueItems(page.tweets)
                finishFirstPage(searchScope, isEmpty: tweets.isEmpty, nextCursor: page.nextCursor)
            case .users:
                let page = try await XClient.shared.searchUsers(query: searchQuery)
                guard paginations[searchScope]?.generation == requestGeneration else { return }
                users = Self.uniqueUsers(page.users)
                finishFirstPage(searchScope, isEmpty: users.isEmpty, nextCursor: page.nextCursor)
            }
        } catch {
            guard paginations[searchScope]?.generation == requestGeneration else { return }
            errors[searchScope] = error.localizedDescription
        }
    }

    func loadNextPage() async {
        let searchScope = scope
        let searchQuery = submittedQuery
        guard XSessionStore.shared.isAuthenticated, !searchQuery.isEmpty, !loadingScopes.contains(searchScope), !loadingMoreScopes.contains(searchScope),
              let pagination = paginations[searchScope], let cursor = pagination.nextCursor else { return }
        let requestGeneration = pagination.generation
        loadingMoreScopes.insert(searchScope)
        paginationErrors[searchScope] = nil
        defer { if paginations[searchScope]?.generation == requestGeneration { loadingMoreScopes.remove(searchScope) } }

        do {
            let freshCount: Int
            let nextCursor: String?
            switch searchScope {
            case .tweets:
                let page = try await XClient.shared.searchTweets(query: searchQuery, cursor: cursor)
                guard isCurrent(searchScope, requestGeneration) else { return }
                let fresh = XTimelinePagination.uniqueItems(page.tweets, excluding: tweets)
                tweets.append(contentsOf: fresh)
                (freshCount, nextCursor) = (fresh.count, page.nextCursor)
            case .users:
                let page = try await XClient.shared.searchUsers(query: searchQuery, cursor: cursor)
                guard isCurrent(searchScope, requestGeneration) else { return }
                let fresh = Self.uniqueUsers(page.users, excluding: users)
                users.append(contentsOf: fresh)
                (freshCount, nextCursor) = (fresh.count, page.nextCursor)
            }
            // X keeps returning a cursor past the last result. A page with nothing new ends
            // the list, and a repeated cursor can't loop forever.
            paginations[searchScope]?.advance(after: cursor, nextCursor: freshCount == 0 ? nil : nextCursor)
        } catch {
            guard isCurrent(searchScope, requestGeneration), !(error is CancellationError) else { return }
            paginationErrors[searchScope] = error.localizedDescription
        }
    }

    private func finishFirstPage(_ searchScope: SearchScope, isEmpty: Bool, nextCursor: String?) {
        // An empty first page shows "No Results" rather than paging through nothing.
        paginations[searchScope]?.finishFirstPage(nextCursor: isEmpty ? nil : nextCursor)
        paginationErrors[searchScope] = nil
    }

    private func isCurrent(_ searchScope: SearchScope, _ generation: UUID) -> Bool {
        paginations[searchScope]?.isCurrent(generation) ?? false
    }

    /// `User` isn't `Identifiable`, so it can't use `XTimelinePagination.uniqueItems`.
    private static func uniqueUsers(_ incoming: [User], excluding existing: [User] = []) -> [User] {
        var seen = Set(existing.map(\.id))
        return incoming.filter { seen.insert($0.id).inserted }
    }
}
