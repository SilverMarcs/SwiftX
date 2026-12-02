import SwiftUI

/// In-app links for mentions, hashtags and cashtags inside post text.
enum TweetLink {
    private static let scheme = "birdie-link"

    static func url(for user: MentionedUser) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "user"
        components.queryItems = [
            URLQueryItem(name: "id", value: String(user.id)),
            URLQueryItem(name: "username", value: user.username),
            URLQueryItem(name: "name", value: user.displayname)
        ]
        return components.url
    }

    static func url(search query: String) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "search"
        components.queryItems = [URLQueryItem(name: "q", value: query)]
        return components.url
    }

    static func destination(for url: URL) -> NavigationDestination? {
        guard url.scheme == scheme, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        func value(_ name: String) -> String? { components.queryItems?.first { $0.name == name }?.value }
        switch components.host {
        case "user":
            guard let id = value("id").flatMap({ Int($0) }), let username = value("username") else { return nil }
            return .userDetail(User(mention: MentionedUser(id: id, username: username, displayname: value("name") ?? username)))
        case "search":
            return value("q").map { .search($0) }
        default:
            return nil
        }
    }
}

extension TweetText {
    var attributedString: AttributedString {
        runs.reduce(into: AttributedString()) { result, run in
            switch run {
            case let .text(text):
                result += AttributedString(text)
            case let .link(display, url):
                result += Self.link(display, to: URL(string: url))
            case let .mention(user):
                result += Self.link("@\(user.username)", to: TweetLink.url(for: user))
            case let .hashtag(tag):
                result += Self.link("#\(tag)", to: TweetLink.url(search: "#\(tag)"))
            case let .cashtag(symbol):
                result += Self.link("$\(symbol)", to: TweetLink.url(search: "$\(symbol)"))
            }
        }
    }

    /// "Replying to @a, @b and @c", with each name tappable.
    var replyingToString: AttributedString? {
        guard !replyingTo.isEmpty else { return nil }
        var result = AttributedString("Replying to ")
        for (index, user) in replyingTo.enumerated() {
            if index > 0 { result += AttributedString(index == replyingTo.count - 1 ? " and " : ", ") }
            result += Self.link("@\(user.username)", to: TweetLink.url(for: user))
        }
        return result
    }

    private static func link(_ text: String, to url: URL?) -> AttributedString {
        var string = AttributedString(text)
        string.link = url
        return string
    }
}

extension User {
    /// A stand-in until the profile loads, from what a mention carries.
    init(mention: MentionedUser) {
        self.init(
            id: mention.id,
            url: "https://x.com/\(mention.username)",
            username: mention.username,
            displayname: mention.displayname,
            bio: .empty,
            created: Date(),
            followersCount: 0,
            friendsCount: 0,
            statusesCount: 0,
            location: nil,
            profileImageUrl: "",
            profileBannerUrl: nil,
            verified: nil,
            blue: nil,
            descriptionLinks: [],
            pinnedIds: []
        )
    }
}
