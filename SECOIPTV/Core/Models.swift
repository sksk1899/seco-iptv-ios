import Foundation

struct IPTVItem: Identifiable, Hashable {
    let id: String
    let name: String
    let category: String
    let streamURL: URL?
    let logoURL: URL?
    let kind: ContentKind
    let seriesID: String?
    let extensionName: String?
}

enum ContentKind: String, CaseIterable, Identifiable {
    case live = "Canlı TV", movies = "Filmler", series = "Diziler"
    var id: String { rawValue }
}

struct XtreamCredentials: Codable {
    var host: String
    var username: String
    var password: String
}

struct XtreamCategory: Decodable { let category_id: String?; let category_name: String? }
struct XtreamStream: Decodable {
    let stream_id: Int?
    let name: String?
    let category_id: String?
    let stream_icon: String?
    let container_extension: String?
    let series_id: Int?
    let cover: String?
}
struct SeriesInfo: Decodable { let episodes: [String: [Episode]]? }
struct Episode: Decodable {
    let id: Int?
    let episode_num: Int?
    let title: String?
    let container_extension: String?
}
struct M3UEntry { let name: String; let group: String; let logo: String?; let url: String }
