import SwiftUI

struct SavedTab: View {
    var body: some View {
        TabNavigationStack {
            SavedPostsView()
        }
    }
}

#Preview {
    SavedTab()
}
