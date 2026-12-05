import Foundation

enum MediaKind: String, Codable, Hashable {
    case series
    case movie
    case live
    case audio
    case unknown

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = MediaKind(rawValue: raw) ?? .unknown
    }
}

struct MediaItem: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let kind: MediaKind
    let poster: String?
    let subtitle: String?
    var sourceID: String?

    enum CodingKeys: String, CodingKey {
        case id, title, kind, poster, subtitle, sourceID
    }
}

struct MediaListResponse: Codable {
    let items: [MediaItem]
    let nextCursor: String?
}

struct MediaEpisode: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let subtitle: String?
    let poster: String?
}

struct MediaGroup: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let episodes: [MediaEpisode]
}

struct MediaDetail: Identifiable, Codable {
    let id: String
    let title: String
    let kind: MediaKind?
    let poster: String?
    let summary: String?
    let groups: [MediaGroup]
}

struct PlayableSource: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let url: String
    let mime: String?
    let summary: String?
    let downloadable: Bool?
}

struct PlayResponse: Codable {
    let sources: [PlayableSource]
}

struct FilterOption: Identifiable, Codable, Hashable {
    var id: String { value }
    let label: String
    let value: String
}

struct FilterDefinition: Identifiable, Codable {
    var id: String { key }
    let key: String
    let label: String
    let type: String
    let `default`: String?
    let options: [FilterOption]?
}

struct InstalledScriptSource: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let category: String
    let version: String
    let fileName: String
    let isBuiltIn: Bool
    var isEnabled: Bool
}

struct NowPlayingMedia: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let artworkURL: String?
    let streamURL: URL
    let isVideo: Bool
    let isLive: Bool
}

struct StreamHistoryEntry: Identifiable, Codable, Hashable {
    let id: UUID
    let title: String
    let urlString: String
    let isVideo: Bool
    let date: Date
}
