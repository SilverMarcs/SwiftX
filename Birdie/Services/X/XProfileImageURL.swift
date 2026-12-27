import Foundation

nonisolated enum XProfileImageURL {
    /// X serves avatars as `…_normal.jpg`, a 48×48 thumbnail. Swap the size suffix for the
    /// 400×400 variant so avatars stay sharp at every size the app draws them.
    static func highResolution(_ url: String) -> String {
        url.replacingOccurrences(of: "_normal.", with: "_400x400.")
    }

    /// Rows draw avatars at 45 pt (135 px at 3x), so the 200×200 variant is sharp and smaller.
    static func rowSize(_ url: String) -> String {
        url.replacingOccurrences(of: "_400x400.", with: "_200x200.")
    }
}
