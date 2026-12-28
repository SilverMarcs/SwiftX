import SwiftUI

extension EnvironmentValues {
    @Entry var bookmarkError: Binding<String?> = .constant(nil)
}

struct TweetBookmarkButton: View {
    let tweet: any TweetContentProtocol
    @Environment(\.bookmarkError) private var errorMessage
    private var bookmarks: XBookmarkStore { .shared }

    var body: some View {
        let isSaved = bookmarks.isBookmarked(tweet)
        Button(isSaved ? "Unsave" : "Save",
               systemImage: isSaved ? "bookmark.fill" : "bookmark",
               action: toggle)
        .disabled(bookmarks.isPending(tweet.id) || !XSessionStore.shared.isAuthenticated)
        .accessibilityValue(isSaved ? "Saved" : "Not saved")
    }

    private func toggle() {
        Task {
            do {
                try await bookmarks.toggle(tweet)
            } catch {
                guard !Task.isCancelled, !(error is CancellationError) else { return }
                errorMessage.wrappedValue = error.localizedDescription
            }
        }
    }
}
