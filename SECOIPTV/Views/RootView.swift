import SwiftUI
import AVKit

struct RootView: View {
    @EnvironmentObject private var store: IPTVStore
    @State private var showSettings = false
    var body: some View {
        TabView(selection:$store.selectedKind) {
            ForEach(ContentKind.allCases) { kind in
                CatalogView(kind:kind).tabItem { Label(kind.rawValue, systemImage: icon(for:kind)) }.tag(kind)
            }
        }
        .tint(.cyan)
        .toolbar {
            ToolbarItem(placement:.topBarTrailing) { Button { showSettings = true } label: { Image(systemName:"gearshape") } }
        }
        .sheet(isPresented:$showSettings) { SettingsView() }
        .sheet(item:$store.selectedItem) { item in PlayerView(item:item) }
        .sheet(item:$store.selectedSeries) { item in EpisodesView(series:item) }
        .alert("SECO IPTV", isPresented:Binding(get:{store.errorMessage != nil}, set:{if !$0 {store.errorMessage=nil}})) { Button("Tamam", role:.cancel) {} } message: { Text(store.errorMessage ?? "") }
    }
    private func icon(for kind:ContentKind)->String { switch kind {case .live:"dot.radiowaves.left.and.right";case .movies:"film";case .series:"tv"} }
}

struct CatalogView: View {
    @EnvironmentObject private var store: IPTVStore
    let kind: ContentKind
    var body: some View {
        NavigationStack {
            VStack(spacing:10) {
                HStack {
                    Picker("Kaynak", selection:$store.source) { Text("Xtream").tag("Xtream"); Text("M3U").tag("M3U") }.pickerStyle(.segmented)
                    Button { Task { await store.loadCatalog() } } label: { Image(systemName:"arrow.clockwise").font(.title3).padding(10).background(.white.opacity(0.1),in:Circle()) }
                }.padding(.horizontal)
                HStack {
                    Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
                    TextField("İçerik ara",text:$store.searchText)
                }.padding(11).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:12)).padding(.horizontal)
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack { ForEach(store.categories,id:\.self) { category in
                        Button(category) { store.selectedCategory = category }
                            .font(.caption.weight(.semibold)).padding(.horizontal,12).padding(.vertical,8)
                            .background(store.selectedCategory == category ? Color.cyan : Color.white.opacity(0.09),in:Capsule())
                            .foregroundStyle(store.selectedCategory == category ? .black : .white)
                    }}.padding(.horizontal)
                }
                if store.isLoading { ProgressView("Katalog yükleniyor…").padding() }
                List(store.visibleItems) { item in
                    Button {
                        if item.kind == .series { Task { await store.openSeries(item); store.selectedSeries = item } }
                        else { store.selectedItem = item }
                    } label: {
                        HStack(spacing:12) {
                            AsyncImage(url:item.logoURL) { image in image.resizable().scaledToFit() } placeholder: { Image(systemName:item.kind == .movies ? "film" : "tv").foregroundStyle(.cyan) }
                                .frame(width:54,height:42).clipShape(RoundedRectangle(cornerRadius:7))
                            VStack(alignment:.leading,spacing:3) {
                                Text(item.name).font(.subheadline.weight(.semibold)).lineLimit(2)
                                Text(item.category).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName:"play.fill").foregroundStyle(.cyan)
                        }.padding(.vertical,3)
                    }.listRowBackground(Color.white.opacity(0.045))
                }.listStyle(.plain)
            }
            .navigationTitle("SECO IPTV")
            .toolbarColorScheme(.dark,for:.navigationBar)
            .onAppear { if store.items.isEmpty { store.selectedKind = kind } }
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: IPTVStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Bağlantı türü") { Picker("Kaynak",selection:$store.source) { Text("Xtream Codes").tag("Xtream"); Text("M3U").tag("M3U") }.pickerStyle(.segmented) }
                if store.source == "Xtream" {
                    Section("Xtream Codes") {
                        TextField("Sunucu adresi (https://...)",text:$store.credentials.host).textInputAutocapitalization(.never).keyboardType(.URL)
                        TextField("Kullanıcı adı",text:$store.credentials.username).textInputAutocapitalization(.never)
                        SecureField("Şifre",text:$store.credentials.password)
                    }
                } else {
                    Section("M3U") { TextField("M3U bağlantısı",text:$store.m3uURL).textInputAutocapitalization(.never).keyboardType(.URL) }
                }
                Section { Button("Bağlantıyı kaydet ve kataloğu yükle") { store.saveConnections(); dismiss(); Task { await store.loadCatalog() } }.bold() }
                Section { Text("Bağlantı bilgileri iPhone Anahtar Zinciri'nde saklanır. Bu prototipte harici sunucu hesabı kullanılmaz.").font(.footnote).foregroundStyle(.secondary) }
            }.navigationTitle("Ayarlar").toolbar { ToolbarItem(placement:.topBarTrailing) { Button("Kapat") { dismiss() } } }
        }
    }
}

struct PlayerView: View {
    let item: IPTVItem
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer?
    @State private var showError = false
    var body: some View {
        NavigationStack {
            VStack(spacing:14) {
                if let player {
                    VideoPlayer(player:player).background(.black).frame(maxHeight:360)
                } else { ProgressView("Yayın açılıyor…").frame(maxHeight:360) }
                Text(item.name).font(.headline).frame(maxWidth:.infinity,alignment:.leading)
                Text("Not: iOS yerleşik oynatıcı HLS ve cihazın desteklediği medya biçimlerini oynatır. Bazı MPEG-TS yayınları veya özel sağlayıcı biçimleri çalışmayabilir.").font(.footnote).foregroundStyle(.secondary)
                Spacer()
            }.padding().navigationTitle("Şimdi İzle").toolbar { ToolbarItem(placement:.topBarTrailing) { Button("Kapat") { player?.pause(); dismiss() } } }
            .onAppear { if let url = item.streamURL { let p = AVPlayer(url:url); player=p; p.play() } else { showError=true } }
            .alert("Oynatma",isPresented:$showError) { Button("Tamam") { dismiss() } } message: { Text("Bu içerik için doğrudan yayın adresi oluşturulamadı.") }
        }
    }
}


struct EpisodesView: View {
    let series: IPTVItem
    @EnvironmentObject private var store: IPTVStore
    var body: some View {
        NavigationStack {
            List(store.episodes) { episode in
                Button { store.selectedItem = episode } label: {
                    HStack { Text(episode.name); Spacer(); Image(systemName:"play.fill").foregroundStyle(.cyan) }
                }
            }.navigationTitle(series.name).toolbar { ToolbarItem(placement:.topBarTrailing) { Button("Kapat") { store.selectedSeries=nil } } }
        }
    }
}
