import Foundation

/// Keeps public operation metadata only. Request cookies, tokens, and user variables are discarded.
final class XOperationRegistry {
    static let shared = XOperationRegistry()

    private let builtIns: [String: XOperation]
    private var operations: [String: XOperation]
    private var failedRefreshes: [String: Date] = [:]
    private var refreshTasks: [String: Task<Void, Never>] = [:]

    private init() {
        builtIns = Dictionary(XOperationCatalog.definitions.compactMap { definition in
            definition.queryID.map { (definition.canonicalName, definition.operation(queryID: $0)) }
        }, uniquingKeysWith: { $1 })
        operations = builtIns
        restore()
    }

    func operation(named name: String) -> XOperation? { operations[XOperationCatalog.canonicalName(name)] }

    /// An observed signed-in web request replaces the built-in metadata.
    func observe(url: String, body: [String: Any], method: String? = nil) {
        guard let endpoint = URL(string: url), Self.isXAPI(endpoint),
              let graphqlIndex = endpoint.pathComponents.firstIndex(of: "graphql"),
              endpoint.pathComponents.count > graphqlIndex + 2 else { return }
        let queryID = endpoint.pathComponents[graphqlIndex + 1]
        let name = endpoint.pathComponents[graphqlIndex + 2]
        guard let definition = XOperationCatalog.definition(named: name), Self.isValidID(queryID) else { return }
        let query = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func object(_ key: String) -> [String: Any]? {
            if let value = body[key] as? [String: Any] { return value }
            let encoded = body[key] as? String ?? query.first(where: { $0.name == key })?.value
            guard let encoded, let data = encoded.data(using: .utf8) else { return nil }
            return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        }
        let variables = object("variables") ?? [:]
        let providers = variables.filter { $0.key.hasPrefix("__relay_internal__pv__") }.compactMapValues { $0 as? Bool }
        let features = object("features")
        let isRelay = !providers.isEmpty || (features == nil && definition.isRelay)
        var cleanEndpoint = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        cleanEndpoint?.query = nil
        cleanEndpoint?.fragment = nil
        guard let cleanURL = cleanEndpoint?.url,
              method == nil || method == definition.method else { return }
        install(definition.operation(queryID: queryID, isRelay: isRelay, endpoint: cleanURL,
                                     features: features?.compactMapValues { $0 as? Bool } ?? [:],
                                     relayVariables: providers.isEmpty ? nil : providers,
                                     fieldToggles: object("fieldToggles")?.compactMapValues { $0 as? Bool }))
        save()
    }

    /// Looks up an operation X rejected as outdated. Discovery only reads public scripts.
    func refresh(for name: String) async {
        let key = XOperationCatalog.canonicalName(name)
        guard !Task.isCancelled, let definition = XOperationCatalog.discoverable(key) else { return }
        guard failedRefreshes[key].map({ Date.now.timeIntervalSince($0) >= 60 }) ?? true else { return }
        let task = refreshTasks[key] ?? Task { await discover(definition) }
        refreshTasks[key] = task
        await task.value
    }

    /// Installs only the requested operation, so one failure can't change others that still work.
    private func discover(_ definition: XOperationDefinition) async {
        guard let route = definition.route else { return }
        let key = definition.canonicalName
        let found = await XOperationDiscovery(timeout: 10).find(definition.name, route: route)
        refreshTasks[key] = nil
        guard let found, Self.isValidID(found.queryID) else {
            failedRefreshes[key] = .now
            return
        }
        failedRefreshes[key] = nil
        let flags = XOperationCatalog.relayVariables(found.relayVariables, for: definition)
        install(definition.operation(queryID: found.queryID, isRelay: true, relayVariables: flags))
        save()
    }

    private func install(_ operation: XOperation) {
        operations[XOperationCatalog.canonicalName(operation.name)] = operation
    }

    /// Metadata learned from discovery or login, kept for later launches of the same build.
    /// Another build's built-in IDs take over.
    private struct Saved: Codable {
        let build: String
        let operations: [String: XOperation]
    }

    private static let savedKey = "XOperationRegistry.learned"

    private static var build: String? {
        guard let info = Bundle.main.infoDictionary,
              let version = info["CFBundleShortVersionString"] as? String,
              let build = info["CFBundleVersion"] as? String else { return nil }
        return "\(version) (\(build))"
    }

    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: Self.savedKey),
              let saved = try? JSONDecoder().decode(Saved.self, from: data),
              let build = Self.build, saved.build == build else { return }
        for (key, operation) in saved.operations {
            guard let definition = XOperationCatalog.definition(named: operation.name),
                  definition.canonicalName == key, definition.method == operation.method,
                  definition.isMutation == operation.isMutation,
                  Self.isXAPI(operation.endpoint), Self.isValidID(operation.queryID) else { continue }
            install(operation)
        }
    }

    private func save() {
        guard let build = Self.build else { return }
        let learned = operations.filter { builtIns[$0.key] != $0.value }
        guard !learned.isEmpty else {
            UserDefaults.standard.removeObject(forKey: Self.savedKey)
            return
        }
        let saved = Saved(build: build, operations: learned)
        guard let data = try? JSONEncoder().encode(saved) else { return }
        UserDefaults.standard.set(data, forKey: Self.savedKey)
    }

    private static func isXAPI(_ url: URL) -> Bool {
        url.scheme == "https" && ["x.com", "api.x.com", "twitter.com", "api.twitter.com"].contains(url.host())
    }

    private static func isValidID(_ id: String) -> Bool {
        !id.isEmpty && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }
}
