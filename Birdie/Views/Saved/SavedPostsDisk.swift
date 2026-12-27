import Foundation

/// Each account has a small manifest and one file per post. Paging writes only
/// the new payloads, and shuffling doesn't require decoding the whole library.
nonisolated struct SavedPostsDisk: Sendable {
    private static let queue = DispatchQueue(label: "Birdie.savedPosts", qos: .utility)
    private let folder: URL
    private var manifest: URL { folder.appending(path: "index.json") }

    init(accountID: Int, root: URL = .applicationSupportDirectory) {
        folder = root.appending(path: "Birdie/Saved/\(accountID)")
    }

    private func readIndex() throws -> SavedPostsIndex {
        guard FileManager.default.fileExists(atPath: manifest.path) else { return SavedPostsIndex() }
        return try JSONDecoder().decode(SavedPostsIndex.self, from: Data(contentsOf: manifest))
    }

    func load() throws -> SavedPostsIndex { try Self.queue.sync { try readIndex() } }

    func read(_ ids: [Int]) async throws -> [Tweet] {
        try await perform {
            let decoder = JSONDecoder()
            return try ids.compactMap { id in
                do {
                    let data = try Data(contentsOf: folder.appending(path: "\(id).json"))
                    let post = try decoder.decode(Tweet.self, from: data)
                    return post.id == id ? post : nil
                } catch is DecodingError {
                    return nil
                } catch CocoaError.fileReadNoSuchFile {
                    return nil
                }
            }
        }
    }

    /// Serialize the entire change, including the cursor. A concurrent bookmark
    /// toggle and a page response must each see the other's committed changes.
    func update(posts: [Tweet], removing: Int? = nil,
                change: @escaping @Sendable (inout SavedPostsIndex) -> Void) async throws -> SavedPostsIndex {
        try await perform {
            let files = FileManager.default
            var index = try readIndex()
            change(&index)
            try files.createDirectory(at: folder, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            for post in posts {
                try encoder.encode(post).write(to: folder.appending(path: "\(post.id).json"), options: .atomic)
            }
            try encoder.encode(index).write(to: manifest, options: .atomic)
            if let removing { try? files.removeItem(at: folder.appending(path: "\(removing).json")) }
            return index
        }
    }

    private func perform<Value: Sendable>(_ work: @escaping @Sendable () throws -> Value) async throws -> Value {
        try await withCheckedThrowingContinuation { continuation in
            Self.queue.async { continuation.resume(with: Result(catching: work)) }
        }
    }

    func remove() {
        Self.queue.sync { try? FileManager.default.removeItem(at: folder) }
    }
}
