import SwiftUI

struct SavedPostsView: View {
    let model: SavedPostsStore
    @AppStorage("savedVideoOrder") private var useSavedOrder = false
    @State private var showingSignIn = false
    @State private var order: SavedPostsOrder = .recent
    @State private var shuffled: [Int] = []
    @State private var tweets: [Tweet] = []
    @State private var loadedRevision = 0
    @State private var limit = 40
    @State private var readError: String?
    @State private var scrollToFirst = false

    private struct Page: Equatable {
        let ids: [Int]
        let revision: Int
    }

    private var ids: [Int] { order == .recent ? model.ids : shuffled }

    var body: some View {
        let visible = Array(ids.prefix(limit))
        ScrollViewReader { proxy in
            List {
                TweetItemsView(tweets: tweets)
                    .environment(\.savedVideoOrder, useSavedOrder ? ids : nil)
                    .frame(maxWidth: 800)
                    .frame(maxWidth: .infinity)
                if let error = readError, !tweets.isEmpty {
                    FeedRetryRow(message: error) { await retry() }
                } else if !tweets.isEmpty, tweets.count == visible.count {
                    if limit < ids.count {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .task(id: limit) { limit += 40 }
                    } else if let error = model.errorMessage {
                        FeedRetryRow(message: error) { await model.retry() }
                    } else if order == .recent && !model.complete && !model.isBuilding {
                        if model.started {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .task(id: model.nextCursor) { await model.loadNextPage() }
                        } else {
                            Button("Load Older Saved Posts") { Task { await model.loadNextPage() } }
                                .disabled(model.isLoading)
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Saved")
            .toolbarTitleDisplayMode(.inlineLarge)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    SavedPostsOrderMenu(order: $order, onShuffle: shuffle)
                }
            }
            .refreshable { await model.refresh() }
            .task { await model.loadIfNeeded() }
            .onChange(of: order) { _, newOrder in
                if newOrder == .shuffled { shuffle() }
                else {
                    limit = 40
                    scrollToFirst = true
                }
            }
            .onChange(of: model.ids) { _, updated in
                guard order == .shuffled else { return }
                // Keep displayed rows stable and mix new history into the entire unread tail.
                let shown = shuffled.prefix(tweets.count).filter(model.contains)
                let known = Set(shown)
                shuffled = shown + updated.filter { !known.contains($0) }.shuffled()
            }
            .task(id: Page(ids: visible, revision: model.contentRevision)) {
                await display(visible)
                if !Task.isCancelled, scrollToFirst, let first = tweets.first {
                    scrollToFirst = false
                    proxy.scrollTo(first.id, anchor: .top)
                }
            }
            .overlay {
                SavedPostsStatusView(model: model, isEmpty: tweets.isEmpty, readError: readError,
                                     signIn: { showingSignIn = true }, retry: { Task { await retry() } })
            }
            .sheet(isPresented: $showingSignIn) { SignInView() }
        }
    }

    private func shuffle() {
        shuffled = model.ids.shuffled()
        limit = 40
        scrollToFirst = true
    }

    private func display(_ visible: [Int]) async {
        do {
            let revision = model.contentRevision
            let cached = revision == loadedRevision ? tweets : []
            var loaded = Dictionary(uniqueKeysWithValues: cached.map { ($0.id, $0) })
            let missing = visible.filter { loaded[$0] == nil }
            if !missing.isEmpty {
                for post in try await model.read(missing) { loaded[post.id] = post }
            }
            guard !Task.isCancelled else { return }
            loadedRevision = revision
            tweets = visible.compactMap { loaded[$0] }
            readError = nil
        } catch {
            if !Task.isCancelled { readError = error.localizedDescription }
        }
    }

    private func retry() async {
        if readError != nil { await display(Array(ids.prefix(limit))) }
        else { await model.retry() }
    }
}

#Preview {
    NavigationStack { SavedPostsView(model: XBookmarkStore.shared.savedPosts) }
        .environment(NavigationPathManager())
}
