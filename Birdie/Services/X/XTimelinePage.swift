import Foundation

nonisolated struct XTimelinePage {
    let tweets: [Tweet]
    let nextCursor: String?
}
