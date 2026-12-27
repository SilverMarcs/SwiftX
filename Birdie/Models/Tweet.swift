//
//  Tweet.swift
//  Birdie
//
//  Created by Zabir Raihan on 13/07/2025.
//

import Foundation

nonisolated enum TweetDateParser {
    // Date formatters are thread-safe, so posts can be parsed off the main actor.
    nonisolated(unsafe) static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    nonisolated(unsafe) static let isoFractionalFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let fallbackFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ssZ"
        return formatter
    }()

    static let twitterFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE MMM dd HH:mm:ss Z yyyy"
        return formatter
    }()

    static func parse(_ value: String) -> Date? {
        if let date = isoFractionalFormatter.date(from: value) { return date }
        if let date = isoFormatter.date(from: value) { return date }
        if let date = fallbackFormatter.date(from: value) { return date }
        if let date = twitterFormatter.date(from: value) { return date }
        return nil
    }

}

// MARK: - Tweet
nonisolated struct Retweet: Codable, Hashable, Identifiable {
    static func == (lhs: Retweet, rhs: Retweet) -> Bool {
        lhs.id == rhs.id
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    let id: Int
    let url: String
    let date: Date
    let user: User
    let text: TweetText
    let replyCount: Int
    let retweetCount: Int
    let likeCount: Int
    let quoteCount: Int
    let conversationId: Int
    let conversationIdStr: String
    let media: Media?
    let card: Card?
    let viewCount: Int?
    let place: Place?
    let inReplyToTweetId: Int?
    let inReplyToTweetIdStr: String?
    let inReplyToUser: InReplyToUser?
    let source: String?
    let sourceUrl: String?
    let sourceLabel: String? // Twitter Web App // Twitter for iPhone
    let isBookmarked: Bool?

    var twitterWebUrl: URL? {
        return URL(string: "https://twitter.com/x/status/\(id)")
    }
}

nonisolated struct Tweet: Hashable, Codable, Identifiable {
    static func == (lhs: Tweet, rhs: Tweet) -> Bool {
        lhs.id == rhs.id
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    let id: Int
    let url: String
    let date: Date
    let user: User
    let text: TweetText
    let replyCount: Int
    let retweetCount: Int
    let likeCount: Int
    let quoteCount: Int
    let conversationId: Int
    let conversationIdStr: String
    let media: Media?
    let card: Card?
    let viewCount: Int?
    let retweetedTweet: Retweet?
    let quotedTweet: Retweet?
    let place: Place?
    let inReplyToTweetId: Int?
    let inReplyToTweetIdStr: String?
    let inReplyToUser: InReplyToUser?
    let source: String?
    let sourceUrl: String?
    let sourceLabel: String?
    let isBookmarked: Bool?

    var twitterWebUrl: URL? {
        return URL(string: "https://twitter.com/x/status/\(id)")
    }
    
    init(from retweet: Retweet) {
        self.id = retweet.id
        self.url = retweet.url
        self.date = retweet.date
        self.user = retweet.user
        self.text = retweet.text
        self.replyCount = retweet.replyCount
        self.retweetCount = retweet.retweetCount
        self.likeCount = retweet.likeCount
        self.quoteCount = retweet.quoteCount
        self.conversationId = retweet.conversationId
        self.conversationIdStr = retweet.conversationIdStr
        self.media = retweet.media
        self.card = retweet.card
        self.viewCount = retweet.viewCount
        self.retweetedTweet = nil  // Since Retweet doesn't have these properties
        self.quotedTweet = nil     // Since Retweet doesn't have these properties
        self.place = retweet.place
        self.inReplyToTweetId = retweet.inReplyToTweetId
        self.inReplyToTweetIdStr = retweet.inReplyToTweetIdStr
        self.inReplyToUser = retweet.inReplyToUser
        self.source = retweet.source
        self.sourceUrl = retweet.sourceUrl
        self.sourceLabel = retweet.sourceLabel
        self.isBookmarked = retweet.isBookmarked
    }
}

// Protocol to unify Tweet and Retweet data access
protocol TweetContentProtocol {
    var savedPost: Tweet { get }
    var id: Int { get }
    var isBookmarked: Bool? { get }
    var user: User { get }
    var date: Date { get }
    var text: TweetText { get }
    var media: Media? { get }
    var card: Card? { get }
    var replyCount: Int { get }
    var retweetCount: Int { get }
    var likeCount: Int { get }
    var twitterWebUrl: URL? { get }
}

extension Tweet: TweetContentProtocol {
    var savedPost: Tweet { self }
}

extension Retweet: TweetContentProtocol {
    var savedPost: Tweet { Tweet(from: self) }
}
