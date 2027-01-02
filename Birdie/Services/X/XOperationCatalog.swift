import Foundation

/// One catalogue drives seeds, aliases, request policy, and public-script discovery.
enum XOperationCatalog {
    private static let relayDefaults = [
        "__relay_internal__pv__xclientsfeaturesappviewerisloggedinrelayprovider": true,
        "__relay_internal__pv__xclientsfeaturestranslationnoteautotranslationenabledrelayprovider": false
    ]

    private static let profileProviders = [
        "__relay_internal__pv__xclientsfeaturesappviewerisloggedinrelayprovider": true,
        "__relay_internal__pv__xclientsfeaturesappviewercansendmoneyrelayprovider": false
    ]

    /// X rejects a request that leaves out a flag its query declares; only the logged-in flag is enabled.
    private static let createTweetProviders = relayDefaults.merging([
        "__relay_internal__pv__xclientsfeaturestranslationgroktranslatedpostenabledrelayprovider": false,
        "__relay_internal__pv__replydownvoteenabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetcomponentspostctapostctafetchenabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetcomponentsgrokanalyzepostrelayprovider": false,
        "__relay_internal__pv__brandpartnerlabelenabledrelayprovider": false,
        "__relay_internal__pv__brandpartnerreviewenabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetcomponentsmediavideochaptersfetchenabledrelayprovider": false,
        "__relay_internal__pv__brandpartnertaggingenabledrelayprovider": false,
        "__relay_internal__pv__composerv2enabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetliveeventpostcontextliveeventpostcontextenabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetsportspostcontextenabledrelayprovider": false
    ]) { current, _ in current }

    private static let bookmarkTimelineProviders = relayDefaults.merging([
        "__relay_internal__pv__xclientsfeaturestweetcomponentsgrokanalyzepostrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestranslationgroktranslatedpostenabledrelayprovider": false,
        "__relay_internal__pv__liveeventpostcontextenabledrelayprovider": false,
        "__relay_internal__pv__sportspostcontextenabledrelayprovider": false,
        "__relay_internal__pv__replydownvoteenabledrelayprovider": false,
        "__relay_internal__pv__postctafetchenabledrelayprovider": false,
        "__relay_internal__pv__timelineuserbioautotranslationrelayprovider": false
    ]) { current, _ in current }

    private static let immersiveProviders = relayDefaults.merging([
        "__relay_internal__pv__xclientsfeaturestweetcomponentssupplementaryframeenabledrelayprovider": false,
        "__relay_internal__pv__replydownvoteenabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetcomponentspostctapostctafetchenabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetcomponentsgrokanalyzepostrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestranslationgroktranslatedpostenabledrelayprovider": true,
        "__relay_internal__pv__brandpartnerlabelenabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetcomponentsmediavideochaptersfetchenabledrelayprovider": false,
        "__relay_internal__pv__composerv2enabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetliveeventpostcontextliveeventpostcontextenabledrelayprovider": false,
        "__relay_internal__pv__xclientsfeaturestweetsportspostcontextenabledrelayprovider": false,
        "__relay_internal__pv__timelineuserbioautotranslationrelayprovider": false
    ]) { current, _ in current }

    private static let articleFieldToggles = ["withArticleRichContentState": false, "withArticlePlainText": false]

    static let definitions: [XOperationDefinition] = [
        .init("HomeLatestTimelineQuery", canonicalName: "HomeLatestTimeline", queryID: "Lk_3-p7nX68Uq1VFYo0m0g", relayVariables: relayDefaults, route: "/home"),
        .init("HomeLatestTimeline", method: "POST", isRelay: false),
        .init("HomeTimelineQuery", canonicalName: "HomeTimeline", queryID: "msrNpQ16xpmF5Um0O4Y_Zg", relayVariables: relayDefaults),
        .init("HomeTimeline", isRelay: false, fieldToggles: articleFieldToggles, route: "/home"),
        .init("UserByScreenName", queryID: "zV0Dg3IJsSZwNMPbNX_EEw", relayVariables: profileProviders, route: "/$username/_profile"),
        .init("UserByRestId", queryID: "xvmVfRLmnr1alc5f2dib0Q", isRelay: false, fieldToggles: articleFieldToggles),
        .init("UserOriginalsTimeline", canonicalName: "UserTweets", queryID: "U9W6pwnA7XeTBja_ql4lbw", relayVariables: relayDefaults, route: "/$username/_profile/"),
        .init("UserTweets", isRelay: false, fieldToggles: articleFieldToggles),
        .init("TweetDetail", queryID: "mw1YqNf95jXRYKKJMGKzgw", relayVariables: relayDefaults, fieldToggles: articleFieldToggles, route: "/$username/status/$id/"),
        .init("SearchByRawQuery", queryID: "mSbI6UIYLPd7b9qkaJ6SAA", relayVariables: relayDefaults, route: "/search"),
        .init("viewerQuery", queryID: "fJ_6rPf08JjvZdq-D2jACg", relayVariables: relayDefaults, route: XOperationDiscovery.startup),
        .init("BookmarkTimeline", queryID: "tBDOyYfnuB07j_kX4_KvqA", relayVariables: bookmarkTimelineProviders, route: "/i/history/"),
        .init("BookmarkAdd", queryID: "9559L3Eb62SZndMSVHIeNw", method: "POST", isMutation: true, route: "/home"),
        .init("BookmarkDelete", queryID: "jTTS9lZmxUq-eYwmY8pHiA", method: "POST", isMutation: true, route: "/home"),
        .init("immersiveTimelineQuery", queryID: "SeHsaXio7ciLlq3UHnGZuA", relayVariables: immersiveProviders, route: "/home"),
        .init("CreateTweet", queryID: "AgrGg6Rt8R3hOHRNYOag5g", method: "POST", isMutation: true,
              relayVariables: createTweetProviders, route: "/compose/post")
    ]

    private static let byName = Dictionary(uniqueKeysWithValues: definitions.map { ($0.name, $0) })

    static func definition(named name: String) -> XOperationDefinition? { byName[name] }

    static func canonicalName(_ name: String) -> String { byName[name]?.canonicalName ?? name }

    /// The name X's web client declares an operation under now, if its scripts still have it.
    static func discoverable(_ canonicalName: String) -> XOperationDefinition? {
        definitions.first { $0.canonicalName == canonicalName && $0.route != nil }
    }

    /// Values for the flags a discovered query declares. Flags Birdie doesn't know stay off.
    static func relayVariables(_ flags: [String], for definition: XOperationDefinition) -> [String: Bool] {
        let known = relayDefaults.merging(definition.relayVariables) { $1 }
        return Dictionary(flags.map { ($0, known[$0] ?? false) }, uniquingKeysWith: { first, _ in first })
    }
}
