import SwiftUI

struct SavedTab: View {
    var body: some View {
        TabNavigationStack {
            SavedPostsView(model: XBookmarkStore.shared.savedPosts)
                .id(XBookmarkStore.shared.accountID)
        }
    }
}

#Preview {
    SavedTab()
}
