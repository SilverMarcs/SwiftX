import Foundation

enum XProfileImageURL {
    /// X serves avatars as `…_normal.jpg`, a 48×48 thumbnail. Swap the size suffix for the
    /// 400×400 variant so avatars stay sharp at every size the app draws them.
    static func highResolution(_ url: String) -> String {
        url.replacingOccurrences(of: "_normal.", with: "_400x400.")
    }
}
