import SwiftUI
import SwiftMediaViewer

/// Birdie's content over each page of the full-screen video viewer: a Save button,
/// shown with the controls just above the scrubber.
struct VideoPageOverlay: View {
    let page: SMVVideoPageContext
    let post: Tweet
    private var bookmarks: XBookmarkStore { .shared }
    @State private var bookmarkError: String?

    var body: some View {
        Group {
            if page.isShowingControls {
                let isSaved = bookmarks.isBookmarked(post)
                Button(isSaved ? "Unsave Post" : "Save Post",
                       systemImage: isSaved ? "bookmark.fill" : "bookmark") {
                    Task {
                        do {
                            try await bookmarks.toggle(post)
                        } catch {
                            guard !(error is CancellationError) else { return }
                            bookmarkError = error.localizedDescription
                        }
                    }
                }
                .labelStyle(.iconOnly)
                .contentTransition(.symbolEffect(.replace))
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
                // Dark glass in light mode too, over the video's black backdrop.
                .environment(\.colorScheme, .dark)
                .disabled(bookmarks.isPending(post.id) || !XSessionStore.shared.isAuthenticated)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .transition(.opacity)
            }
        }
        .alert("Couldn't Update Saved Post", isPresented: Binding {
            bookmarkError != nil
        } set: { if !$0 { bookmarkError = nil } }) { } message: {
            Text(bookmarkError ?? "Please try again.")
        }
        .onChange(of: page.isCurrent, initial: true) { _, isCurrent in
            if isCurrent { XSeenPosts.shared.markSeen(id: page.item.id) }
        }
    }
}
