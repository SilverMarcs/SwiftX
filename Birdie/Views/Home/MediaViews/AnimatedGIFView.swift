import SwiftUI
import SwiftMediaViewer

/// An X "GIF", which is a short silent MP4. It loops muted inline like X does.
struct AnimatedGIFView: View {
    @AppStorage("autoplay") private var autoplay: Bool = true

    let gif: AnimatedMedia

    var body: some View {
        SMVVideo(videoURL: gif.videoUrl,
                 thumbnailURL: URL(string: gif.thumbnailUrl),
                 autoplay: autoplay,
                 autoplayDelay: .milliseconds(300),
                 muteOnPlay: true)
            .overlay(alignment: .bottomLeading) {
                Text("GIF")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.6), in: .rect(cornerRadius: 4))
                    .padding(8)
                    .allowsHitTesting(false)
            }
            .clipShape(.rect(cornerRadius: 12))
            .aspectRatio(displayAspectRatio, contentMode: .fit)
            .frame(maxHeight: 720)
            .frame(maxWidth: .infinity)
    }

    /// Kept within 9:16 portrait and 3:1 landscape, like ``VideoView``.
    private var displayAspectRatio: CGFloat {
        min(max(gif.aspectRatio ?? 16 / 9, 9 / 16), 3)
    }
}
