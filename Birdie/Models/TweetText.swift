import Foundation

/// A post's text the way X shows it: links by their short display form, mentions, hashtags
/// and cashtags tappable, and the t.co links for attached media and quotes left out.
nonisolated struct TweetText: Codable, Hashable {
    enum Run: Codable, Hashable {
        case text(String)
        case link(display: String, url: String)
        case mention(MentionedUser)
        case hashtag(String)
        case cashtag(String)
    }

    var runs: [Run]
    /// Reply mentions X hides from the start of the text and shows as "Replying to".
    var replyingTo: [MentionedUser] = []

    static let empty = TweetText(runs: [])

    var isEmpty: Bool { runs.isEmpty }
}

nonisolated extension TweetText {
    /// What the parser knows about a post's text.
    struct Entities {
        var links: [Link] = []
        var mentions: [MentionedUser] = []
        /// t.co links for media, the quoted post and the card, which X drops from the end of the text.
        var trailingURLs: Set<String> = []
        /// The hidden reply mentions, from `display_text_range`.
        var hiddenPrefix: String?
        var isReply = false
    }

    init(_ raw: String, entities: Entities = Entities()) {
        var text = raw
        var replyingTo: [MentionedUser] = []
        let mentions = Dictionary(entities.mentions.map { ($0.username.lowercased(), $0) }) { first, _ in first }

        if let prefix = entities.hiddenPrefix, !prefix.isEmpty, text.hasPrefix(prefix) {
            text.removeFirst(prefix.count)
            replyingTo = Self.mentionNames(in: prefix).compactMap { mentions[$0.lowercased()] }
        } else if entities.isReply {
            // Without a display range, the reply mentions are the leading run X knows about.
            while let match = text.firstMatch(of: /^[@＠](\w{1,15})(?!\w)\s*/), let user = mentions[String(match.1).lowercased()] {
                replyingTo.append(user)
                text.removeFirst(match.0.count)
            }
        }

        text = text.decodingHTMLEntities()
        let links = Dictionary(entities.links.compactMap { link in link.tcourl.map { ($0, link) } }) { first, _ in first }

        var runs: [Run] = []
        var trailing: [Run] = []  // Removable links waiting to see whether any text follows.
        var cursor = text.startIndex
        func append(_ run: Run) {
            runs.append(contentsOf: trailing)
            trailing = []
            runs.append(run)
        }

        for match in Self.token.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let range = Range(match.range, in: text) else { continue }
            func group(_ index: Int) -> String? { Range(match.range(at: index), in: text).map { String(text[$0]) } }
            if cursor < range.lowerBound { append(.text(String(text[cursor..<range.lowerBound]))) }
            cursor = range.upperBound
            let token = String(text[range])

            if let tco = group(1) {
                let link = links[tco]
                let run = Run.link(display: link?.text ?? link?.url ?? tco, url: link?.url ?? tco)
                // Only media, quote and card links lack a URL entity, and X puts them last.
                if link == nil || entities.trailingURLs.contains(tco) { trailing.append(run) } else { append(run) }
            } else if let name = group(2) {
                if let user = mentions[name.lowercased()] { append(.mention(user)) } else { append(.text(token)) }
            } else if let tag = group(3), tag.contains(where: { !$0.isNumber }) {
                append(.hashtag(tag))
            } else if let symbol = group(4) {
                append(.cashtag(symbol))
            } else {
                append(.text(token))
            }
        }
        if cursor < text.endIndex {
            let rest = String(text[cursor...])
            if rest.contains(where: { !$0.isWhitespace }) { append(.text(rest)) }
        }

        self.init(runs: Self.trimmed(Self.merged(runs)), replyingTo: replyingTo)
    }

    /// t.co links, then mentions, hashtags and cashtags that don't continue a word.
    private static let token = try! NSRegularExpression(pattern: #"(https?://t\.co/[A-Za-z0-9]+)|(?<![\w@＠])[@＠](\w{1,15})(?!\w)|(?<![\w&#＃])[#＃](\w+)|(?<![\w$])\$([A-Za-z]{1,6}(?:[._][A-Za-z]{1,2})?)(?!\w)"#)

    private static func mentionNames(in text: String) -> [String] {
        text.matches(of: /[@＠](\w{1,15})/).map { String($0.1) }
    }

    private static func merged(_ runs: [Run]) -> [Run] {
        runs.reduce(into: []) { result, run in
            if case let .text(next) = run, case let .text(previous)? = result.last {
                result[result.count - 1] = .text(previous + next)
            } else {
                result.append(run)
            }
        }
    }

    private static func trimmed(_ runs: [Run]) -> [Run] {
        var runs = runs
        if case let .text(first)? = runs.first {
            let text = String(first.drop(while: \.isWhitespace))
            if text.isEmpty { runs.removeFirst() } else { runs[0] = .text(text) }
        }
        if case let .text(last)? = runs.last {
            let text = String(last.reversed().drop(while: \.isWhitespace).reversed())
            if text.isEmpty { runs.removeLast() } else { runs[runs.count - 1] = .text(text) }
        }
        return runs
    }
}
