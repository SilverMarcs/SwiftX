import SwiftUI

/// A tab's navigation stack: every destination, plus mention and hashtag links opened in place.
/// Other links go to the app's handler.
struct TabNavigationStack<Root: View>: View {
    @ViewBuilder let root: Root
    @State private var navManager = NavigationPathManager()
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack(path: $navManager.path) {
            root
                .navigationDestination(for: NavigationDestination.self) { destination in
                    switch destination {
                    case .tweetDetail(let tweet):
                        TweetDetailView(tweet: tweet)
                    case .userDetail(let user):
                        UserDetailView(user: user)
                    case .search(let query):
                        TweetSearchResultsView(query: query)
                    case .settings:
                        SettingsView()
                    }
                }
        }
        .environment(navManager)
        .environment(\.openURL, OpenURLAction { url in
            if let destination = TweetLink.destination(for: url) {
                navManager.path.append(destination)
            } else {
                openURL(url)
            }
            return .handled
        })
    }
}
