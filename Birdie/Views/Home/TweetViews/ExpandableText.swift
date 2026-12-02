import SwiftUI

struct ExpandableText: View {
    let text: TweetText
    var maxCharacters = 400
    @State private var isExpanded = false

    var body: some View {
        let full = text.attributedString
        let isLong = full.characters.count > maxCharacters
        VStack(alignment: .leading) {
            if isLong && !isExpanded {
                let end = full.index(full.startIndex, offsetByCharacters: maxCharacters)
                Text(AttributedString(full[full.startIndex..<end]) + AttributedString("…"))
            } else {
                Text(full)
            }

            if isLong {
                Button(isExpanded ? "Show Less" : "Show More") { isExpanded.toggle() }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
            }
        }
    }
}
