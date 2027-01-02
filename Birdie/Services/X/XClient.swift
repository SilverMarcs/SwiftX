import Foundation

/// All X calls use the signed-in account's web session. No API credentials are bundled.
struct XClient {
    static let shared = XClient()

    private let session: URLSession
    private let registry = XOperationRegistry.shared
    private let sessionStore = XSessionStore.shared

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 30
        session = URLSession(configuration: configuration, delegate: XRedirectPolicy(), delegateQueue: nil)
    }

    func verify(credentials: XCredentials) async throws -> XAccount {
        let json = try await perform("viewerQuery", variables: [:], credentials: credentials)
        guard let viewer = (json["data"] as? [String: Any])?["viewer"] as? [String: Any],
              let results = viewer["user_results"] as? [String: Any],
              let user = results["result"] as? [String: Any],
              let id = (user["rest_id"] as? String).flatMap(Int.init),
              let core = user["core"] as? [String: Any],
              let username = core["screen_name"] as? String, !username.isEmpty,
              let name = core["name"] as? String else { throw XClientError.sessionExpired }
        return XAccount(id: id, username: username, displayName: name,
                        profileImageURL: (user["avatar"] as? [String: Any])?["image_url"] as? String)
    }

    func fetchFeed(filter: FeedFilter, cursor: String? = nil) async throws -> XTimelinePage {
        var page = try await fetchFeedPage(filter: filter, cursor: cursor)
        // Ranked feeds can answer a first-page request with only a cursor. Follow it a few
        // times so a refresh doesn't replace the list with nothing.
        guard cursor == nil else { return page }
        for _ in 0..<3 {
            guard page.tweets.isEmpty, let next = page.nextCursor else { break }
            page = try await fetchFeedPage(filter: filter, cursor: next)
        }
        return page
    }

    private func fetchFeedPage(filter: FeedFilter, cursor: String?) async throws -> XTimelinePage {
        let operation: String
        var variables: [String: Any] = ["count": 20]
        switch filter {
        case .recent, .popular:
            operation = "HomeLatestTimeline"
            variables["enableRanking"] = filter == .popular
            variables["includePromotedContent"] = false
        case .forYou:
            operation = "HomeTimeline"
            variables["includePromotedContent"] = false
        }
        if let cursor { variables["cursor"] = cursor }
        else { variables["requestContext"] = "launch" }
        let seen = XSeenPosts.shared.pending()
        if !seen.isEmpty { variables["seenTweetIds"] = seen }
        let page = try await XTimelineResponse.page(from: perform(operation, variables: variables))
        XSeenPosts.shared.remove(seen)
        return page
    }

    func fetchProfile(userID: Int, username: String? = nil) async throws -> XProfile {
        let json: [String: Any]
        if let username, !username.isEmpty {
            json = try await perform("UserByScreenName", variables: ["screenName": username, "withIdentity": true])
        } else {
            json = try await perform("UserByRestId", variables: ["userId": String(userID), "withSafetyModeUserFields": true])
        }
        guard let data = json["data"] as? [String: Any],
              let result = (data["user_result_by_screen_name"] as? [String: Any])?["result"] as? [String: Any]
                ?? (data["user"] as? [String: Any])?["result"] as? [String: Any],
              let normalized = XPayloadNormalizer.normalize(["user": result]) as? [String: Any],
              let user = XPostParser.parseUsers(from: normalized).first(where: { $0.id == userID }) else {
            throw XClientError.invalidResponse
        }
        let perspectives = result["relationship_perspectives"] as? [String: Any] ?? [:]
        let legacy = result["legacy"] as? [String: Any] ?? [:]
        guard let following = perspectives["following"] as? Bool ?? result["following"] as? Bool ?? legacy["following"] as? Bool else {
            // An unknown relationship must never be displayed as "not following".
            if userID == sessionStore.account?.id { return XProfile(user: user, relationship: XRelationship(isFollowing: false)) }
            throw XClientError.invalidResponse
        }
        let requested = perspectives["follow_request_sent"] as? Bool
            ?? result["follow_request_sent"] as? Bool ?? legacy["follow_request_sent"] as? Bool ?? false
        return XProfile(user: user, relationship: XRelationship(isFollowing: following, isRequested: requested))
    }

    func fetchUserTweets(userID: Int, username: String? = nil) async throws -> [Tweet] {
        var variables: [String: Any] = [
            "userId": String(userID), "count": 20, "includePromotedContent": false,
            "withVoice": true, "withV2Timeline": true, "sortByMostLiked": false, "cursor": NSNull()
        ]
        if let username { variables["screenName"] = username }
        return try await XTimelineResponse.page(from: perform("UserTweets", variables: variables)).tweets
    }

    func fetchReplies(tweetID: Int) async throws -> [Tweet] {
        let json = try await perform("TweetDetail", variables: [
            "focalTweetId": String(tweetID), "referrer": "tweet", "withFocalTweet": true,
            "cursor": NSNull(), "rankingMode": "Relevance"
        ])
        return try await XTimelineResponse.page(from: json).tweets.filter { $0.inReplyToTweetId == tweetID }
    }

    /// Uses X's default "Top" ranking. "Latest" returns every match by time, mostly spam for common words.
    func searchTweets(query: String, cursor: String? = nil) async throws -> XTimelinePage {
        try await XTimelineResponse.page(from: search(query: query, product: "Top", cursor: cursor))
    }

    func searchUsers(query: String, cursor: String? = nil) async throws -> (users: [User], nextCursor: String?) {
        let page = try XUserSearchResponse(json: await search(query: query, product: "People", cursor: cursor))
        return (page.users, page.nextCursor)
    }

    func setFollowing(userID: Int, following: Bool, username: String? = nil) async throws -> XRelationship {
        guard userID != sessionStore.account?.id else { throw XClientError.apiError }
        let accountID = sessionStore.activeAccountID
        guard let credentials = sessionStore.credentials, credentials.isValid else { throw XClientError.signedOut }
        // X's web client follows through this older endpoint rather than GraphQL.
        let action = following ? "create" : "destroy"
        var request = URLRequest(url: URL(string: "https://api.x.com/1.1/friendships/\(action).json")!)
        request.httpMethod = "POST"
        request.httpShouldHandleCookies = false
        request.allHTTPHeaderFields = credentials.headers
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "content-type")
        request.httpBody = Data("user_id=\(userID)".utf8)
        let json = try await send(request, credentials: credentials, accountID: accountID).validated()
        guard json["id_str"] as? String == String(userID) else { throw XClientError.invalidResponse }
        try Task.checkCancellation()
        // Protected accounts may return a request instead of an immediate follow.
        do {
            return try await fetchProfile(userID: userID, username: username).relationship
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // The write succeeded; a failed refetch shouldn't report it as failed.
            // A follow of a protected account shows as Following until the next refresh.
            return XRelationship(isFollowing: following)
        }
    }

    /// Posts a text reply and returns the new post's ID.
    @discardableResult
    func postReply(to tweetID: Int, text: String) async throws -> Int {
        let json = try await perform("CreateTweet", variables: [
            "tweet_text": text,
            "reply": ["in_reply_to_tweet_id": String(tweetID), "exclude_reply_user_ids": [String]()],
            "isEdit": false
        ])
        guard let create = (json["data"] as? [String: Any])?["create_tweet"] as? [String: Any],
              let results = create["tweet_results"] as? [String: Any],
              let id = (results["rest_id"] as? String).flatMap(Int.init) else { throw XClientError.apiError }
        return id
    }

    /// Fetches one page of results. The caller keeps the cursor to load the next one.
    private func search(query: String, product: String, cursor: String?) async throws -> [String: Any] {
        var variables: [String: Any] = ["rawQuery": query, "product": product, "querySource": "typed_query", "count": 20, "withMediaGridTweet": false]
        if let cursor { variables["cursor"] = cursor }
        return try await perform("SearchByRawQuery", variables: variables)
    }

    func perform(_ name: String, variables: [String: Any], credentials override: XCredentials? = nil) async throws -> [String: Any] {
        try Task.checkCancellation()
        // A request stays with the account it started on, even if the user switches meanwhile.
        let accountID = override == nil ? sessionStore.activeAccountID : nil
        guard let credentials = override ?? sessionStore.credentials, credentials.isValid else { throw XClientError.signedOut }
        guard var operation = registry.operation(named: name) else { throw XClientError.operationUnavailable }
        for attempt in 0..<2 {
            let request = try XGraphQLRequest.make(operation: operation, variables: variables, credentials: credentials)
            let reply = try await send(request, credentials: credentials, accountID: accountID)
            // 404 means X retired the query ID, so nothing ran and even a write is safe to send again.
            // 400 and 422 mean a query's inputs changed.
            let isOutdated = reply.status == 404 || (!operation.isMutation && [400, 422].contains(reply.status))
            if attempt == 0, isOutdated {
                await registry.refresh(for: name)
                try Task.checkCancellation()
                if let refreshed = registry.operation(named: name), refreshed != operation {
                    operation = refreshed
                    continue
                }
            }
            return try reply.validated()
        }
        throw XClientError.invalidResponse
    }

    private struct Reply {
        let status: Int
        let json: [String: Any]?
        var codes: [Int] { (json?["errors"] as? [[String: Any]] ?? []).compactMap { $0["code"] as? Int } }

        func validated() throws -> [String: Any] {
            if let code = codes.first { throw XClientError.apiErrorCode(code) }
            guard (200..<300).contains(status) else { throw XClientError.httpStatus(status) }
            guard let json else { throw XClientError.invalidResponse }
            if let errors = json["errors"] as? [Any], !errors.isEmpty { throw XClientError.apiError }
            return json
        }
    }

    /// Sends one request, turning an expired session or a rate limit into an error.
    private func send(_ request: URLRequest, credentials: XCredentials, accountID: Int?) async throws -> Reply {
        let (body, response) = try await session.data(for: request)
        try Task.checkCancellation()
        guard let response = response as? HTTPURLResponse else { throw XClientError.invalidResponse }
        let reply = await Reply(status: response.statusCode, json: Self.decode(body))
        try Task.checkCancellation()
        if reply.status == 401 || reply.codes.contains(where: [32, 89, 215, 239].contains) {
            if let accountID { sessionStore.expire(accountID: accountID, credentials: credentials) }
            throw XClientError.sessionExpired
        }
        if reply.status == 429 || reply.codes.contains(88) { throw XClientError.rateLimited }
        return reply
    }

    /// Decodes a response away from the main actor; a timeline page is hundreds of kilobytes.
    @concurrent
    private static func decode(_ body: Data) async -> sending [String: Any]? {
        (try? JSONSerialization.jsonObject(with: body)) as? [String: Any]
    }
}
