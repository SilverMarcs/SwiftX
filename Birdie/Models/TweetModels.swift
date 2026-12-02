//
//  Link.swift
//  Birdie
//
//  Created by Zabir Raihan on 14/07/2025.
//

import Foundation

// MARK: - Link
struct Link: Codable, Hashable {
    let url: String
    let text: String?
    let tcourl: String?
}

// MARK: - Media
struct Media: Codable {
    let photos: [Photo]?
    let videos: [Video]?
    let animated: [AnimatedMedia]?
}

// MARK: - Photo
struct Photo: Codable {
    let url: String
}

// MARK: - Video
struct Video: Codable {
    let thumbnailUrl: String
    let variants: [VideoVariant]
    let duration: Int
    let views: Int?
    /// Width divided by height, from X's media metadata. `nil` when X omits it.
    let aspectRatio: Double?
}

// MARK: - VideoVariant
struct VideoVariant: Codable {
    let contentType: String
    let bitrate: Int?
    let url: String
}

// MARK: - AnimatedMedia
struct AnimatedMedia: Codable {
    let thumbnailUrl: String
    let videoUrl: String
}

// MARK: - Place
struct Place: Codable {
    let id: String
    let fullName: String
    let name: String
    let type: String
    let country: String
    let countryCode: String
}

// MARK: - InReplyToUser
struct InReplyToUser: Codable {
    let id: Int
    let username: String
    let displayname: String
}

// MARK: - Card
/// A link preview from X's own card data, sized before its image loads.
struct Card: Codable, Hashable {
    /// Where a tap goes.
    let url: String
    let title: String?
    let domain: String?
    let imageURL: String?
    /// A wide image above the title (`summary_large_image`, `player`), or a small thumbnail beside it (`summary`).
    let isLarge: Bool
}

