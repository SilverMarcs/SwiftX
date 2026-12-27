import Foundation
import Observation

@MainActor
@Observable
final class XProfileStore {
    // User equality compares IDs; observing the response also publishes updated profile fields.
    private var profile: XProfile?
    private(set) var tweets: [Tweet] = []
    private(set) var relationship: XRelationship?
    private(set) var isLoading = false
    private(set) var isMutating = false
    private(set) var profileErrorMessage: String?
    private(set) var tweetsErrorMessage: String?
    private(set) var relationshipErrorMessage: String?

    @ObservationIgnored private let initialUser: User
    /// The account `relationship` was loaded for. After switching accounts, following
    /// stays disabled until a refresh loads the new account's relationship.
    private var relationshipAccountID: Int?
    @ObservationIgnored private var requestID = UUID()
    /// The last load in which both requests succeeded, so returning to this screen can reuse it.
    @ObservationIgnored private var lastLoad: (accountID: Int?, date: Date, followChanges: Int)?
    /// Counts follow attempts on any profile, so every copy of a profile reloads after one.
    private static var followChanges = 0

    init(user: User) {
        initialUser = user
    }

    var user: User { profile?.user ?? initialUser }

    var isOwnAccount: Bool {
        XSessionStore.shared.account?.id == user.id
    }

    var canChangeFollowing: Bool {
        let session = XSessionStore.shared
        return session.isAuthenticated && session.activeAccountID == relationshipAccountID
            && !isOwnAccount && relationship != nil && profileErrorMessage == nil && !isLoading && !isMutating
    }

    var followButtonTitle: String {
        guard let relationship else { return "Follow" }
        if relationship.isRequested { return "Requested" }
        return relationship.isFollowing ? "Unfollow" : "Follow"
    }

    var followAccessibilityLabel: String {
        if relationship?.isRequested == true { return "Cancel follow request for @\(user.username)" }
        return "\(followButtonTitle) @\(user.username)"
    }

    /// Reappearing skips the load when one succeeded for the active account in the last minute
    /// and no follow changed since. Pull to refresh and Try Again always call `load()`.
    func loadIfNeeded() async {
        if let lastLoad, lastLoad.accountID == XSessionStore.shared.activeAccountID,
           lastLoad.followChanges == Self.followChanges, Date.now.timeIntervalSince(lastLoad.date) < 60 { return }
        await load()
    }

    func load() async {
        let session = XSessionStore.shared
        let accountID = session.activeAccountID
        guard session.isAuthenticated, !isLoading, !isMutating else { return }
        let id = UUID()
        let followChanges = Self.followChanges
        requestID = id
        lastLoad = nil
        isLoading = true
        profileErrorMessage = nil
        tweetsErrorMessage = nil
        defer { if requestID == id { isLoading = false } }

        // Posts need only the ID and username, so both requests run at once.
        let user = user
        async let fetchedProfile = XClient.shared.fetchProfile(userID: user.id, username: user.username)
        async let fetchedTweets = XClient.shared.fetchUserTweets(userID: user.id, username: user.username)

        do {
            let profile = try await fetchedProfile
            guard isCurrent(id) else { return }
            self.profile = profile
            relationship = profile.relationship
            relationshipAccountID = accountID
            relationshipErrorMessage = nil
            prepareFollowing()
        } catch {
            guard isCurrent(id), !(error is CancellationError) else { return }
            profileErrorMessage = error.localizedDescription
        }

        do {
            let result = try await fetchedTweets
            guard isCurrent(id) else { return }
            tweets = result
        } catch {
            guard isCurrent(id), !(error is CancellationError) else { return }
            tweetsErrorMessage = error.localizedDescription
        }

        if profileErrorMessage == nil, tweetsErrorMessage == nil {
            lastLoad = (accountID, .now, followChanges)
        }
    }

    func toggleFollowing() async {
        guard canChangeFollowing, let relationship else { return }
        let id = requestID
        let shouldFollow = Self.shouldFollow(relationship)
        isMutating = true
        relationshipErrorMessage = nil
        defer {
            Self.followChanges += 1
            if requestID == id { isMutating = false }
        }

        do {
            let result = try await XClient.shared.setFollowing(userID: user.id, following: shouldFollow, username: user.username)
            guard isCurrent(id) else { return }
            self.relationship = result
            prepareFollowing()
        } catch {
            guard isCurrent(id), !(error is CancellationError) else { return }
            relationshipErrorMessage = error.localizedDescription
        }
    }

    /// Starts discovery for the write the follow button would send next.
    private func prepareFollowing() {
        guard let relationship, !isOwnAccount else { return }
        XClient.shared.prepareFollowing(Self.shouldFollow(relationship))
    }

    private static func shouldFollow(_ relationship: XRelationship) -> Bool {
        !relationship.isFollowing && !relationship.isRequested
    }

    private func isCurrent(_ id: UUID) -> Bool {
        requestID == id && !Task.isCancelled
    }
}
