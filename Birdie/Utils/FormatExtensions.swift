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
        
        // Common HTML entities
        let entities: [(String, String)] = [
            ("&amp;", "&"),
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
            ("&#38;", "&"),
        ]
        
        for (entity, replacement) in entities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        
        return result
    }
}
