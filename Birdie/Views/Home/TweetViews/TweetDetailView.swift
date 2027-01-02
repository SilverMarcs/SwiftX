//
//  TweetDetailView.swift
//  Birdie
//
//  Created by Zabir Raihan on 14/07/2025.
//

import SwiftUI

struct TweetDetailView: View {
    let tweet: Tweet
    @State private var replies: [Tweet] = []
    /// A post with no direct replies would otherwise refetch on every return to it.
    @State private var loaded = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingReply = false

    var body: some View {
        List {
            TweetView(tweet: tweet, onReply: { showingReply = true })
                .onAppear { XSeenPosts.shared.markSeen(tweet) }
                .frame(maxWidth: 800)
                .frame(maxWidth: .infinity)
                .listRowSeparator(.hidden, edges: .top)
                .listRowSeparator(.visible, edges: .bottom)
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }

            // Loaded replies stay while they reload, for example after posting a reply.
            if replies.isEmpty {
                if isLoading {
                    UniversalProgressView()
                        .frame(maxWidth: 800)
                        .frame(maxWidth: .infinity)
                } else if let errorMessage {
                    FeedRetryRow(message: errorMessage) { await loadReplies() }
                }
            } else {
                if let errorMessage, !isLoading {
                    FeedRetryRow(message: errorMessage) { await loadReplies() }
                }

                Text("Replies")
                    .font(.title2)
                    .bold()
                    .frame(maxWidth: 800, alignment: .leading)
                    .frame(maxWidth: .infinity)
                    .listRowSeparator(.hidden)
                
                TweetItemsView(tweets: replies)
                    .frame(maxWidth: 800)
                    .frame(maxWidth: .infinity)
            }
        }
        .listStyle(.plain)
        .navigationTitle("Post")
        .toolbarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingReply) {
            ReplyComposerView(tweet: tweet) {
                Task { await loadReplies() }
            }
        }
        .tipPrompt(appName: "Birdie", openedID: tweet.id)
        .task {
            if !loaded {
                await loadReplies()
            }
        }
    }

    private func loadReplies() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        
        do {
            let fetched = try await XClient.shared.fetchReplies(tweetID: tweet.id)
            try Task.checkCancellation()
            withAnimation {
                replies = fetched
            }
            loaded = true
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            errorMessage = error.localizedDescription
        }
    }
}
