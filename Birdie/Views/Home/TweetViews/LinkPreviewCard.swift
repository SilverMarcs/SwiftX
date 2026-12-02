import SwiftUI
import SwiftMediaViewer

/// The card X shows for a post's link. Its size is fixed before the image loads, so the
/// post doesn't grow while scrolling.
struct LinkPreviewCard: View {
    let card: Card

    var body: some View {
        if let url = URL(string: card.url) {
            SwiftUI.Link(destination: url) {
                Group {
                    if card.isLarge {
                        VStack(alignment: .leading, spacing: 0) {
                            if let imageURL = card.imageURL {
                                // X crops large card images to 1.91:1.
                                Color.clear
                                    .aspectRatio(1.91, contentMode: .fit)
                                    .overlay { CachedAsyncImage(url: URL(string: imageURL), targetSize: 1000).aspectRatio(contentMode: .fill) }
                                    .clipped()
                            }
                            caption
                        }
                    } else {
                        HStack(spacing: 0) {
                            if let imageURL = card.imageURL {
                                CachedAsyncImage(url: URL(string: imageURL), targetSize: 300)
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 88, height: 88)
                                    .clipped()
                            }
                            caption
                        }
                    }
                }
                .background(.background.secondary)
                .clipShape(.rect(cornerRadius: 12))
                .overlay { RoundedRectangle(cornerRadius: 12).stroke(.separator, lineWidth: 0.5) }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let domain = card.domain {
                Text(domain)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let title = card.title {
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
    }
}
