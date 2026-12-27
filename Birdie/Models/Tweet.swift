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
        if let date = fastDate(value) { return date }
        if let date = isoFractionalFormatter.date(from: value) { return date }
        if let date = isoFormatter.date(from: value) { return date }
        if let date = fallbackFormatter.date(from: value) { return date }
        if let date = twitterFormatter.date(from: value) { return date }
        return nil
    }

    /// Reads X's two everyday layouts without a formatter. Every post and every author carries
    /// a date, and each formatter call costs tens of microseconds on the main actor, so a page
    /// spent milliseconds here. Any other layout, or a value out of range, goes to the formatters.
    private static func fastDate(_ value: String) -> Date? {
        var value = value
        return value.withUTF8 { bytes in
            switch bytes.count {
            case 20: iso(bytes)      // 2026-12-24T13:19:24Z, as XPayloadNormalizer writes it
            case 30: twitter(bytes)  // Wed Dec 24 13:19:24 +0000 2026
            default: nil
            }
        }
    }

    private static func iso(_ bytes: UnsafeBufferPointer<UInt8>) -> Date? {
        func at(_ index: Int, _ character: Unicode.Scalar) -> Bool { bytes[index] == UInt8(ascii: character) }
        guard at(4, "-"), at(7, "-"), at(10, "T"), at(13, ":"), at(16, ":"), at(19, "Z"),
              let year = number(bytes, 0, 4), let month = number(bytes, 5, 2), let day = number(bytes, 8, 2),
              let hour = number(bytes, 11, 2), let minute = number(bytes, 14, 2), let second = number(bytes, 17, 2)
        else { return nil }
        return date(year: year, month: month, day: day, hour: hour, minute: minute, second: second, offset: 0)
    }

    private static let monthNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        .map { Array($0.utf8) }
    private static let weekdayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].map { Array($0.utf8) }

    private static func twitter(_ bytes: UnsafeBufferPointer<UInt8>) -> Date? {
        func at(_ index: Int, _ character: Unicode.Scalar) -> Bool { bytes[index] == UInt8(ascii: character) }
        func matches(_ name: [UInt8], at start: Int) -> Bool { name.indices.allSatisfy { bytes[start + $0] == name[$0] } }
        guard at(3, " "), at(7, " "), at(10, " "), at(13, ":"), at(16, ":"), at(19, " "), at(25, " "),
              at(20, "+") || at(20, "-"),
              // Like the formatter, any weekday name is accepted without checking it against the date.
              weekdayNames.contains(where: { matches($0, at: 0) }),
              let monthIndex = monthNames.firstIndex(where: { matches($0, at: 4) }),
              let day = number(bytes, 8, 2), let hour = number(bytes, 11, 2), let minute = number(bytes, 14, 2),
              let second = number(bytes, 17, 2), let offsetHours = number(bytes, 21, 2),
              let offsetMinutes = number(bytes, 23, 2), let year = number(bytes, 26, 4), offsetHours < 24, offsetMinutes < 60
        else { return nil }
        let offset = (offsetHours * 3600 + offsetMinutes * 60) * (at(20, "-") ? -1 : 1)
        return date(year: year, month: monthIndex + 1, day: day, hour: hour, minute: minute, second: second, offset: offset)
    }

    private static func number(_ bytes: UnsafeBufferPointer<UInt8>, _ start: Int, _ count: Int) -> Int? {
        var value = 0
        for index in start..<start + count {
            let digit = Int(bytes[index]) - 48
            guard (0...9).contains(digit) else { return nil }
            value = value * 10 + digit
        }
        return value
    }

    private static func date(year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int, offset: Int) -> Date? {
        let isLeap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        let monthLengths = [31, isLeap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        guard (1000...9999).contains(year), (1...12).contains(month), (1...monthLengths[month - 1]).contains(day),
              hour < 24, minute < 60, second < 60 else { return nil }
        // Days from the civil date, after Howard Hinnant's `days_from_civil`.
        let shiftedYear = month <= 2 ? year - 1 : year
        let era = shiftedYear / 400
        let yearOfEra = shiftedYear - era * 400
        let dayOfYear = (153 * ((month + 9) % 12) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        let days = era * 146_097 + dayOfEra - 719_468
        let seconds = days * 86_400 + hour * 3600 + minute * 60 + second - offset
        return Date(timeIntervalSince1970: TimeInterval(seconds))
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
