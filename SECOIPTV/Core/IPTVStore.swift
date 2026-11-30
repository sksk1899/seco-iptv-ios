import Foundation
import SwiftUI

@MainActor final class IPTVStore: ObservableObject {
    @Published var credentials = XtreamCredentials(host:"", username:"", password:"")
    @Published var m3uURL = ""
    @Published var source: String = "Xtream"
    @Published var items: [IPTVItem] = []
    @Published var selectedKind: ContentKind = .live
    @Published var selectedCategory = "Tümü"
    @Published var searchText = ""
    @Published var selectedItem: IPTVItem?
    @Published var selectedSeries: IPTVItem?
    @Published var episodes: [IPTVItem] = []
    @Published var errorMessage: String?
    @Published var isLoading = false
    private let client = IPTVClient()

    init() {
        if let saved = KeychainStore.load(XtreamCredentials.self, account:"xtream") { credentials = saved }
        if let savedURL = KeychainStore.load(String.self, account:"m3u") { m3uURL = savedURL }
    }

    var categories: [String] { ["Tümü"] + Array(Set(visibleBase.map{$0.category})).sorted{$0.localizedStandardCompare($1) == .orderedAscending} }
    private var visibleBase: [IPTVItem] { items.filter{$0.kind == selectedKind} }
    var visibleItems: [IPTVItem] {
        visibleBase.filter { item in
            (selectedCategory == "Tümü" || item.category == selectedCategory) &&
            (searchText.isEmpty || item.name.localizedCaseInsensitiveContains(searchText))
        }
    }

    func saveConnections() {
        if !credentials.host.isEmpty { try? KeychainStore.save(credentials, account:"xtream") }
        if !m3uURL.isEmpty { try? KeychainStore.save(m3uURL, account:"m3u") }
    }

    func loadCatalog() async {
        isLoading = true; errorMessage = nil
        defer { isLoading = false }
        do {
            var loaded: [IPTVItem] = []
            if source == "Xtream" {
                guard URL(string: credentials.host)?.scheme != nil, !credentials.username.isEmpty, !credentials.password.isEmpty else { throw NSError(domain:"SECO", code:1, userInfo:[NSLocalizedDescriptionKey:"Sunucu adresi, kullanıcı adı ve şifre gerekli."]) }
                loaded = try await client.xtreamItems(credentials:credentials, kind:selectedKind)
            } else {
                guard let url = URL(string:m3uURL), url.scheme == "https" || url.scheme == "http" else { throw NSError(domain:"SECO", code:2, userInfo:[NSLocalizedDescriptionKey:"Geçerli bir M3U adresi gir."]) }
                loaded = try await client.m3uItems(url:url)
            }
            items = loaded; selectedCategory = "Tümü"
            saveConnections()
            if loaded.isEmpty { errorMessage = "Bu bölümde içerik bulunamadı." }
        } catch { errorMessage = error.localizedDescription }
    }

    func openSeries(_ item: IPTVItem) async {
        guard let id = item.seriesID else { return }
        isLoading = true; defer { isLoading = false }
        do { episodes = try await client.seriesEpisodes(credentials:credentials, seriesID:id) }
        catch { errorMessage = "Dizi bölümleri alınamadı: \(error.localizedDescription)" }
    }
}
