//
//  TweetItemsView.swift
//  Birdie
//
//  Created by Zabir Raihan on 16/07/2025.
//

import SwiftUI

/// Rows for a list of posts. Every post shown is reported to X as seen.
struct TweetItemsView: View {
    let tweets: [Tweet]
    var onAppear: @MainActor (Tweet) -> Void = { _ in }
    @Environment(NavigationPathManager.self) private var navManager

    var body: some View {
        ForEach(tweets) { tweet in
            TweetView(tweet: tweet, onOpen: {
                navManager.path.append(NavigationDestination.tweetDetail(tweet))
            })
            .onAppear {
                XSeenPosts.shared.markSeen(tweet)
                onAppear(tweet)
            }
            .listRowSeparator(.visible, edges: .bottom)
            .listRowSeparator(.hidden, edges: .top)
            .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
        }
    }
}
