import Foundation

/// Selects people from a search page in server order. Post results use `XTimelineResponse`.
struct XUserSearchResponse {
    let users: [User]
    let nextCursor: String?

    init(json: [String: Any]) throws {
        guard let instructions = XTimelineResponse.instructions(in: json) else { throw XClientError.invalidResponse }

        // Later pages can move the Bottom cursor into a TimelineReplaceEntry instruction.
        let entries = instructions.flatMap { instruction in
            (instruction["entries"] as? [[String: Any]] ?? []) + [instruction["entry"] as? [String: Any]].compactMap { $0 }
        }
        var ids: [Int] = []
        var cursor: String?
        for entry in entries {
            guard !XTimelineResponse.isPromoted(entry), let content = entry["content"] as? [String: Any] else { continue }
            if (content["cursorType"] ?? content["cursor_type"]) as? String == "Bottom" {
                cursor = content["value"] as? String
            }
            guard let itemContent = (content["itemContent"] ?? content["content"]) as? [String: Any],
                  !XTimelineResponse.isPromoted(itemContent),
                  let result = XPayloadNormalizer.result(in: itemContent, key: "user_results"),
                  let id = (result["rest_id"] as? String).flatMap(Int.init) else { continue }
            ids.append(id)
        }

        let normalized = XPayloadNormalizer.normalize(json) as? [String: Any] ?? [:]
        let parsed = Dictionary(XPostParser.parseUsers(from: normalized).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        users = ids.compactMap { parsed[$0] }
        nextCursor = cursor
        guard ids.isEmpty || !users.isEmpty else { throw XClientError.invalidResponse }
    }
}
