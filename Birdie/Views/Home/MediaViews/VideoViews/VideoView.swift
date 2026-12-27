import SwiftUI
import SwiftMediaViewer

extension EnvironmentValues {
    @Entry var savedVideoOrder: [Int]? = nil
    @Entry var timelineRowID: Int? = nil
}

struct VideoView: View {
    @Environment(\.savedVideoOrder) private var savedVideoOrder
    @Environment(\.timelineRowID) private var timelineRowID
    @AppStorage("autoplay") var autoplay: Bool = true
    @AppStorage("muteOnPlay") var muteOnPlay: Bool = true

    let video: Video
    let tweet: any TweetContentProtocol
    @State private var showVideo = false
    @State private var viewer = Viewer()

    private final class Viewer {
        weak var feed: ImmersiveVideoFeed?
    }

    var body: some View {
        Group {
            if autoplay || showVideo {
                // Loads at once over X's poster frame, so the video starts on the
                // thumbnail and takes over in place. Autoplay waits briefly so
                // videos flicked past don't start playing.
                SMVVideo(videoURL: video.playbackVariant?.url ?? "",
                         thumbnailURL: URL(string: video.thumbnailUrl),
                         autoplay: true,
                         autoplayDelay: showVideo ? .zero : .milliseconds(300),
                         muteOnPlay: muteOnPlay,
                         viewer: .custom(itemID: String(tweet.id), scrubber: .withControls, feed: makeFeed) { page in
                             if let id = Int(page.item.id),
                                let post = id == tweet.id ? tweet.savedPost : viewer.feed?.posts[id] {
                                 VideoPageOverlay(page: page, post: post)
                             }
                         })
            } else {
                Button(action: play) {
                    CachedAsyncImage(url: URL(string: video.thumbnailUrl), targetSize: 600)
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(
                            Image(systemName: "play.fill")
                                .imageScale(.large)
                                .padding()
                                .glassEffect(in: .circle)
                                .foregroundStyle(.white)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Play video")
            }
        }
        .clipShape(.rect(cornerRadius: 12))
        .aspectRatio(displayAspectRatio, contentMode: .fit)
        // Portrait videos use their full height on iPhone; this only stops a
        // tall video from outgrowing a wide iPad column, and centers it there.
        .frame(maxHeight: 720)
        .frame(maxWidth: .infinity)
    }

    /// The video's own shape, kept within 9:16 portrait and 3:1 landscape.
    private var displayAspectRatio: CGFloat {
        let ratio = video.aspectRatio ?? 16 / 9
        return min(max(ratio, 9 / 16), 3)
    }

    private func play() {
        showVideo = true
    }

    /// Called each time the full-screen viewer opens.
    private func makeFeed() -> any SMVVideoFeed {
        if let feed = viewer.feed { return feed }
        let feed = ImmersiveVideoFeed(pinnedTweetID: tweet.id, initialVideoURL: video.playbackURL)
        if let savedVideoOrder {
            feed.useSavedPosts(savedVideoOrder, startingAt: timelineRowID ?? tweet.id)
        }
        viewer.feed = feed
        return feed
    }
}
