//
//  FormatExtensions.swift
//  Birdie
//
//  Created by Zabir Raihan on 14/07/2025.
//

import Foundation

nonisolated extension String {
    /// Decodes HTML entities in a string (e.g., &amp; -> &, &lt; -> <)
    func decodingHTMLEntities() -> String {
        var result = self
        
        let entities: [(String, String)] = [
            ("&lt;", "<"),
            ("&gt;", ">"),
            ("&quot;", "\""),
            ("&apos;", "'"),
            ("&#39;", "'"),
            ("&nbsp;", " "),
            ("&#x27;", "'"),
            ("&#x2F;", "/"),
            ("&#34;", "\""),
            ("&#60;", "<"),
            ("&#62;", ">"),
            // Ampersands go last so an escaped entity such as `&amp;lt;` decodes to `&lt;`, not `<`.
            ("&#38;", "&"),
            ("&amp;", "&"),
        ]
        
        for (entity, replacement) in entities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        
        return result
    }
}
