import Foundation

extension XClient {
    /// The endless video timeline X shows after a video is opened full screen.
    ///
    /// X seeds it with the opened post (`pinnedTweetId`). `pageName` is required, but its value
    /// doesn't change the results, so every screen sends the same one. The
    /// opened post itself is not repeated in the results. Pages hold roughly a dozen videos.
    func fetchImmersiveVideos(pinnedTweetID: Int, cursor: String? = nil) async throws -> XTimelinePage {
        let variables: [String: Any] = [
            "pinnedTweetId": String(pinnedTweetID),
            "pageName": "home",
            "cursor": cursor ?? NSNull()
        ]
        return try await XTimelineResponse.page(from: perform("immersiveTimelineQuery", variables: variables))
    }
}
