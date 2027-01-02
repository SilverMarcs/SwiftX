import Foundation

/// Reads current GraphQL operation IDs from the public scripts of X's web client.
///
/// Script names are content hashes, so they can't be guessed. The `startup-dynamic` script
/// holds X's route table, and each route lists the scripts its page loads. Only those are fetched.
nonisolated struct XOperationDiscovery {
    struct Operation: Sendable {
        let queryID: String
        /// Flags the query declares. X rejects a request that leaves one out.
        let relayVariables: [String]
    }

    /// Stands in for a route when the operation is in the script every page starts with.
    static let startup = "startup"

    private let session: URLSession
    private let deadline: Date

    init(timeout: TimeInterval) {
        // Deliberately carries no cookies or cached responses from any signed-in session.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        session = URLSession(configuration: configuration)
        deadline = Date.now.addingTimeInterval(timeout)
    }

    /// Finds an operation by name in the scripts one X route loads.
    @concurrent
    func find(_ name: String, route: String) async -> Operation? {
        defer { session.invalidateAndCancel() }
        guard let root = URL(string: "https://x.com"), let html = await fetch(root) else { return nil }
        // X patches single scripts after a deploy by mapping their old address to a new one.
        let replacements = Dictionary(
            Self.matches(#""(https://[^"]+\.js)":\s*"(https://[^"]+\.js)""#, in: html).map { ($0[0], $0[1]) },
            uniquingKeysWith: { first, _ in first }
        )
        let isStartup = route == Self.startup
        let pattern = #"(https://abs\.twimg\.com/[\w./-]+/startup-"# + (isStartup ? "" : "dynamic-") + #"\w+\.js)"#
        guard let listed = Self.matches(pattern, in: html).first?[0],
              let url = URL(string: replacements[listed] ?? listed),
              let script = await fetch(url) else { return nil }
        if isStartup { return Self.operation(name, in: script) }

        // Scripts are listed relative to the folder above the route table's own.
        let base = url.deletingLastPathComponent().deletingLastPathComponent()
        let scripts = Self.scripts(for: route, in: script).compactMap { path in
            let address = base.appending(path: path).absoluteString
            return URL(string: replacements[address] ?? address)
        }
        return await withTaskGroup(of: Operation?.self) { group in
            for script in scripts {
                group.addTask { await fetch(script).flatMap { Self.operation(name, in: $0) } }
            }
            for await operation in group {
                guard let operation else { continue }
                group.cancelAll()
                return operation
            }
            return nil
        }
    }

    /// The scripts a route loads. Its loaders sit just before it in the table, each with indexes into one shared list.
    private static func scripts(for route: String, in table: String) -> Set<String> {
        guard let list = matches(#"__vite__mapDeps=.*?\[("[^\]]*")\]"#, in: table).first?[0] else { return [] }
        let paths = matches(#""([^"]+)""#, in: list).map { $0[0] }
        var found = Set<String>()
        var searchRange = table.startIndex..<table.endIndex
        while let match = table.range(of: "(`\(route)`)(", range: searchRange) {
            let start = table.index(match.lowerBound, offsetBy: -1500, limitedBy: table.startIndex) ?? table.startIndex
            for groups in matches(#"__vite__mapDeps\(\[([\d,]+)\]\)"#, in: String(table[start..<match.lowerBound])) {
                for index in groups[0].split(separator: ",").compactMap({ Int($0) }) where paths.indices.contains(index) {
                    found.insert(paths[index])
                }
            }
            searchRange = match.upperBound..<table.endIndex
        }
        return found.filter { $0.hasSuffix(".js") }
    }

    private static func operation(_ name: String, in script: String) -> Operation? {
        guard script.contains(name) else { return nil }
        let pattern = #"params:\s*\{id:\s*[`"]([\w-]+)[`"],metadata:\s*\{[^}]*\},name:\s*[`"](\w+)[`"],operationKind:\s*[`"]\w+[`"],text:\s*null(?:,providedVariables:\s*\{([^}]*)\})?"#
        guard let groups = matches(pattern, in: script).first(where: { $0[1] == name }) else { return nil }
        let flags = groups.count > 2 ? matches(#"(__relay_internal__pv__\w+)"#, in: groups[2]).map { $0[0] } : []
        return Operation(queryID: groups[0], relayVariables: flags)
    }

    private func fetch(_ url: URL) async -> String? {
        let remaining = deadline.timeIntervalSinceNow
        guard remaining > 0, !Task.isCancelled, url.scheme == "https",
              ["x.com", "abs.twimg.com"].contains(url.host()) else { return nil }
        guard let (data, response) = try? await session.data(for: URLRequest(url: url, timeoutInterval: remaining)),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Each match's capture groups, leaving out groups that took no part.
    private static func matches(_ pattern: String, in source: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: source, range: NSRange(source.startIndex..., in: source)).map { match in
            (1..<match.numberOfRanges).compactMap { Range(match.range(at: $0), in: source).map { String(source[$0]) } }
        }
    }
}
