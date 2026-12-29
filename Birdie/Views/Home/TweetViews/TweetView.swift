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

    // List provides one context menu per row. Only rows with a quote need
    // to distinguish which post the user pressed.
    @ViewBuilder
    private func menuTarget(isQuote: Bool, @ViewBuilder content: () -> some View) -> some View {
        if tweet.quotedTweet == nil {
            content()
        } else {
            #if os(iOS)
            content().gesture(MenuTouch { menuOnQuote = isQuote })
            #else
            content().onHover { inside in
                if inside { menuOnQuote = isQuote }
            }
            #endif
        }
    }

    private func embeddedPost(_ post: Retweet, isQuote: Bool) -> some View {
        menuTarget(isQuote: isQuote) {
            Button {
                navManager.path.append(NavigationDestination.tweetDetail(Tweet(from: post)))
            } label: {
                RetweetView(tweet: post)
            }
            .buttonStyle(.plain)
        }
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
            menuTarget(isQuote: false) {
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

#if os(iOS)
// Fail immediately after touch-down so the list, buttons and context menu
// can recognize their own gestures.
private struct MenuTouch: UIGestureRecognizerRepresentable {
    let onTouch: () -> Void

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.onTouch = onTouch
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: Recognizer, context: Context) {
        recognizer.onTouch = onTouch
    }

    final class Recognizer: UIGestureRecognizer {
        var onTouch: (() -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            onTouch?()
            state = .failed
        }
    }
}
#endif
