//
//  TweetView.swift
//  Birdie
//
//  Created by Zabir Raihan on 14/07/2025.
//

import SwiftUI

struct TweetView: View {
    let tweet: Tweet
    var onOpen: (() -> Void)?
    var onReply: (() -> Void)?
    @Environment(NavigationPathManager.self) private var navManager
    
    @State private var menuOnQuote = false
    @State private var bookmarkError: String?

    private var menuTweet: any TweetContentProtocol {
        if menuOnQuote, let quote = tweet.quotedTweet { return quote }
        if let retweet = tweet.retweetedTweet { return retweet }
        return tweet
    }

    // List provides one context menu per row. Track where the touch began
    // without recognizing a second long press or competing with the menu.
    private func trackPress(onQuote: Bool) -> some Gesture {
        LongPressGesture(minimumDuration: .infinity)
            .onChanged { _ in menuOnQuote = onQuote }
    }

    private func embeddedPost(_ post: Retweet, isQuote: Bool) -> some View {
        Button {
            navManager.path.append(NavigationDestination.tweetDetail(Tweet(from: post)))
        } label: {
            RetweetView(tweet: post)
        }
        .buttonStyle(.plain)
        .simultaneousGesture(trackPress(onQuote: isQuote), isEnabled: tweet.quotedTweet != nil)
    }

    @ViewBuilder private var post: some View {
        if tweet.retweetedTweet != nil {
            TweetHeader(tweet: tweet)
            Label("Retweeted", systemImage: "arrow.2.squarepath")
                .labelStyle(RetweetLabel())
        } else {
            TweetContentView(tweet: tweet, onReply: onReply)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Group {
                if let onOpen {
                    Button(action: onOpen) {
                        VStack(alignment: .leading, spacing: 10) { post }
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                } else {
                    post
                }
            }
            .simultaneousGesture(trackPress(onQuote: false), isEnabled: tweet.quotedTweet != nil)
            
            if let quotedTweet = tweet.quotedTweet {
                embeddedPost(quotedTweet, isQuote: true)
            }
            
            if let retweet = tweet.retweetedTweet {
                embeddedPost(retweet, isQuote: false)
            }
        }
        .environment(\.timelineRowID, tweet.id)
        .contentShape(.rect)
        .textSelection(.enabled)
        #if os(iOS)
        .contentShape(.contextMenuPreview, .rect(cornerRadius: 10))
        #endif
        .contextMenu {
            TweetActions(tweet: menuTweet)
        } preview: {
            TweetMenuPreview(tweet: menuTweet)
        }
        // The menu closes before a bookmark request can report an error.
        .environment(\.bookmarkError, $bookmarkError)
        .alert("Couldn't Update Saved Post", isPresented: Binding {
            bookmarkError != nil
        } set: { if !$0 { bookmarkError = nil } }) { } message: {
            Text(bookmarkError ?? "Please try again.")
        }
    }
}
