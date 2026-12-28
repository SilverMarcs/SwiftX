import SwiftUI
import SwiftMediaViewer

struct TweetContentView: View {
    let tweet: any TweetContentProtocol
    /// Shows a Reply button beside the actions menu when set.
    var onReply: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TweetHeader(tweet: tweet)
            postBody
        }
        .contentShape(.rect)
    }

    private var postBody: some View {
        VStack(alignment: .leading) {
            if let replyingTo = tweet.text.replyingToString {
                Text(replyingTo)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if !tweet.text.isEmpty {
                ExpandableText(text: tweet.text)
                    .font(.body)
            }

            if let card = tweet.card {
                LinkPreviewCard(card: card)
            }

            if let media = tweet.media {
                MediaView(media: media, tweet: tweet)
            }

            HStack {
                TweetEngagementView(tweet: tweet)

                Spacer()

                HStack {
                    if let onReply {
                        Button(action: onReply) {
                            // Smaller glyph and no vertical padding, so the menu sets the row height.
                            Label("Reply", systemImage: "arrowshape.turn.up.left")
                                .labelStyle(.iconOnly)
                                .font(.caption)
                                .frame(maxHeight: .infinity)
                                .padding(.horizontal, 10)
                                .background(.background.secondary, in: .capsule)
                                .contentShape(.capsule)
                        }
                        .buttonStyle(.plain)
                    }

                    Menu("Post actions", systemImage: "ellipsis") {
                        TweetActions(tweet: tweet)
                    }
                    .labelStyle(.iconOnly)
                    .frame(maxHeight: .infinity)
                    .padding(8)
                    .background(.background.secondary, in: .capsule)
                }
                // Keeps the Reply and menu capsules the same height.
                .fixedSize(horizontal: false, vertical: true)
            }
            .labelStyle(CustomLabelStyle())
            .foregroundStyle(.secondary)
        }
    }
}

struct TweetActions: View {
    let tweet: any TweetContentProtocol
    @Environment(NavigationPathManager.self) private var navManager

    var body: some View {
        Button("@\(tweet.user.username)", systemImage: "person") {
            navManager.path.append(NavigationDestination.userDetail(tweet.user))
        }

        Divider()

        TweetBookmarkButton(tweet: tweet)

        if let url = tweet.twitterWebUrl {
            SwiftUI.Link(destination: url) {
                Label("Open in X", systemImage: "arrow.up.right")
            }
            ShareLink(item: url) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
    }
}

struct TweetMenuPreview: View {
    let tweet: any TweetContentProtocol

    var body: some View {
        let thumbnail = tweet.media?.photos?.first?.url ?? tweet.media?.videos?.first?.thumbnailUrl ?? tweet.card?.imageURL
        return HStack {
            VStack(alignment: .leading, spacing: 8) {
                UserHeader(user: tweet.user)
                if !tweet.text.isEmpty {
                    Text(tweet.text.attributedString)
                        .lineLimit(3)
                } else if let title = tweet.card?.title {
                    Text(title)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
            if let thumbnail, let url = URL(string: thumbnail) {
                CachedAsyncImage(url: url, targetSize: 300)
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 70, height: 70)
                    .clipShape(.rect(cornerRadius: 12))
            }
        }
        .padding(15)
        .frame(maxWidth: 400)
        .fixedSize(horizontal: false, vertical: true)
    }
}
