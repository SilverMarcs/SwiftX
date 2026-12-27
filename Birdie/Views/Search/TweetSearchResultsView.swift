import SwiftUI

/// Latest posts for a tapped hashtag or cashtag.
struct TweetSearchResultsView: View {
    let query: String
    @State private var store = SearchStore()

    var body: some View {
        List {
            TweetItemsView(tweets: store.tweets)
                .frame(maxWidth: 800)
                .frame(maxWidth: .infinity)

            if store.nextCursor != nil {
                if let error = store.paginationErrorMessage {
                    FeedRetryRow(message: error) { await store.loadNextPage() }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listRowSeparator(.hidden)
                        .task(id: store.pageID) { await store.loadNextPage() }
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            if store.isLoading && store.tweets.isEmpty {
                UniversalProgressView()
            } else if let error = store.errorMessage {
                ContentUnavailableView {
                    Label("Search Failed", systemImage: "exclamationmark.magnifyingglass")
                } description: {
                    Text(error)
                } actions: {
                    Button("Try Again") { Task { await store.submit() } }
                }
            } else if store.hasSearched, store.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .navigationTitle(query)
        .toolbarTitleDisplayMode(.inline)
        .task {
            guard !store.hasSearched else { return }
            store.scope = .tweets
            store.query = query
            await store.submit()
        }
        .refreshable { await store.submit() }
    }
}
