import Foundation

actor IPTVClient {
    private let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 30
        c.timeoutIntervalForResource = 90
        return URLSession(configuration: c)
    }()

    func xtreamItems(credentials: XtreamCredentials, kind: ContentKind) async throws -> [IPTVItem] {
        let catsAction: String
        let streamsAction: String
        switch kind {
        case .live: catsAction = "get_live_categories"; streamsAction = "get_live_streams"
        case .movies: catsAction = "get_vod_categories"; streamsAction = "get_vod_streams"
        case .series: catsAction = "get_series_categories"; streamsAction = "get_series"
        }
        async let catsData = request(credentials: credentials, action: catsAction)
        async let streamsData = request(credentials: credentials, action: streamsAction)
        let categories = try JSONDecoder().decode([XtreamCategory].self, from: await catsData)
        let streams = try JSONDecoder().decode([XtreamStream].self, from: await streamsData)
        let map = Dictionary(uniqueKeysWithValues: categories.compactMap { c -> (String, String)? in
            guard let id = c.category_id, let name = c.category_name else { return nil }; return (id, name)
        })
        return streams.compactMap { row in
            guard let id = row.stream_id, let name = row.name else { return nil }
            let ext = row.container_extension ?? (kind == .live ? "ts" : "m3u8")
            let path: String
            switch kind {
            case .live: path = "live/\(credentials.username)/\(credentials.password)/\(id).\(ext)"
            case .movies: path = "movie/\(credentials.username)/\(credentials.password)/\(id).\(ext)"
            case .series: return IPTVItem(id: "series-\(id)", name: name, category: map[row.category_id ?? ""] ?? "Diğer", streamURL: nil, logoURL: URL(string: row.cover ?? row.stream_icon ?? ""), kind: kind, seriesID: String(id), extensionName: nil)
            }
            return IPTVItem(id: "\(kind.rawValue)-\(id)", name: name, category: map[row.category_id ?? ""] ?? "Diğer", streamURL: URL(string: credentials.host.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/" + path), logoURL: URL(string: row.stream_icon ?? ""), kind: kind, seriesID: nil, extensionName: ext)
        }
    }

    func seriesEpisodes(credentials: XtreamCredentials, seriesID: String) async throws -> [IPTVItem] {
        var components = URLComponents(string: credentials.host.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/player_api.php")!
        components.queryItems = [URLQueryItem(name:"username", value:credentials.username), URLQueryItem(name:"password", value:credentials.password), URLQueryItem(name:"action", value:"get_series_info"), URLQueryItem(name:"series_id", value:seriesID)]
        let (data, _) = try await session.data(from: components.url!)
        let info = try JSONDecoder().decode(SeriesInfo.self, from: data)
        return (info.episodes ?? [:]).values.flatMap{$0}.compactMap { ep in
            guard let id = ep.id else { return nil }
            let ext = ep.container_extension ?? "m3u8"
            let url = credentials.host.trimmingCharacters(in: CharacterSet(charactersIn:"/")) + "/series/\(credentials.username)/\(credentials.password)/\(id).\(ext)"
            return IPTVItem(id:"episode-\(id)", name:ep.title ?? "Bölüm \(ep.episode_num ?? 0)", category:"Bölümler", streamURL:URL(string:url), logoURL:nil, kind:.series, seriesID:nil, extensionName:ext)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func m3uItems(url: URL) async throws -> [IPTVItem] {
        let (data, _) = try await session.data(from: url)
        let text = String(decoding: data, as: UTF8.self)
        var entries: [IPTVItem] = []
        var name = "Kanal", group = "Diğer", logo: String?
        for line0 in text.components(separatedBy: .newlines) {
            let line = line0.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("#EXTINF:") {
                let parts = line.components(separatedBy: ",")
                name = parts.last?.trimmingCharacters(in: .whitespaces) ?? "Kanal"
                group = attribute("group-title", in: line) ?? "Diğer"
                logo = attribute("tvg-logo", in: line)
            } else if !line.isEmpty && !line.hasPrefix("#"), let stream = URL(string: line) {
                entries.append(IPTVItem(id:"m3u-\(entries.count)", name:name, category:group, streamURL:stream, logoURL:URL(string:logo ?? ""), kind:.live, seriesID:nil, extensionName:stream.pathExtension))
            }
        }
        return entries
    }

    private func attribute(_ key: String, in line: String) -> String? {
        let pattern = "\\b\(NSRegularExpression.escapedPattern(for:key))=\\\"([^\\\"]*)\\\""
        guard let regex = try? NSRegularExpression(pattern:pattern), let match = regex.firstMatch(in:line, range:NSRange(line.startIndex..., in:line)), let range = Range(match.range(at:1), in:line) else { return nil }
        return String(line[range])
    }

    private func request(credentials: XtreamCredentials, action: String) async throws -> Data {
        var c = URLComponents(string: credentials.host.trimmingCharacters(in: CharacterSet(charactersIn:"/")) + "/player_api.php")!
        c.queryItems = [URLQueryItem(name:"username", value:credentials.username), URLQueryItem(name:"password", value:credentials.password), URLQueryItem(name:"action", value:action)]
        let (data, response) = try await session.data(from:c.url!)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }
}
