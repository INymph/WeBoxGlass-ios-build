import SwiftUI

struct RadioView: View {
    @EnvironmentObject private var player: PlayerManager
    @State private var stations: [MediaItem] = []
    @State private var selectedRegion: String = "local"
    @State private var selectedTag: String = "all"
    @State private var searchText: String = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let runtime = WeBoxJSRuntime()
    private let columns = [GridItem(.adaptive(minimum: 155), spacing: 14)]

    private let regions = [
        FilterOption(label: "本地热门", value: "local"),
        FilterOption(label: "全球", value: "all"),
        FilterOption(label: "中国", value: "CN"),
        FilterOption(label: "日本", value: "JP"),
        FilterOption(label: "美国", value: "US")
    ]

    private let tags = [
        FilterOption(label: "全部", value: "all"),
        FilterOption(label: "音乐", value: "music"),
        FilterOption(label: "新闻", value: "news"),
        FilterOption(label: "古典", value: "classical"),
        FilterOption(label: "爵士", value: "jazz"),
        FilterOption(label: "放松", value: "ambient")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                GlassSectionHeader(title: "全球电台", subtitle: "Radio Browser 实时音频广播")

                searchBar

                filterRow(options: regions, selection: $selectedRegion)
                filterRow(options: tags, selection: $selectedTag)

                if isLoading && stations.isEmpty {
                    ProgressView("正在连接全球电台目录…")
                        .tint(.cyan)
                        .padding(.top, 48)
                } else if let errorMessage, stations.isEmpty {
                    VStack(spacing: 10) {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.85))
                            .multilineTextAlignment(.center)
                        Button("重试") {
                            Task { await loadStations() }
                        }
                        .buttonStyle(LiquidGlassButtonStyle(haptic: .medium))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .liquidGlassCapsule(tint: .cyan)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .liquidGlass(cornerRadius: 20)
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(stations) { station in
                            Button {
                                playStation(station)
                            } label: {
                                MediaPosterCard(item: station, aspectRatio: 1.0)
                            }
                            .buttonStyle(LiquidGlassButtonStyle(haptic: .medium))
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 140)
        }
        .refreshable {
            HapticManager.shared.trigger(.light)
            await loadStations()
        }
        .task {
            if stations.isEmpty {
                await loadStations()
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white.opacity(0.65))
            TextField("搜索电台名称…", text: $searchText)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
                .submitLabel(.search)
                .onSubmit {
                    HapticManager.shared.trigger(.selection)
                    Task { await loadStations() }
                }
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    Task { await loadStations() }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.55))
                }
                .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .liquidGlassCapsule()
    }

    private func filterRow(options: [FilterOption], selection: Binding<String>) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options) { opt in
                    let isSelected = selection.wrappedValue == opt.value
                    Button {
                        selection.wrappedValue = opt.value
                        Task { await loadStations() }
                    } label: {
                        Text(opt.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.88))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(
                                isSelected ? Color.cyan : Color.white.opacity(0.08),
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().strokeBorder(Color.white.opacity(isSelected ? 0 : 0.2), lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(LiquidGlassButtonStyle(haptic: .selection))
                }
            }
        }
    }

    private func loadStations() async {
        isLoading = true
        errorMessage = nil
        do {
            let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let res: MediaListResponse
            if trimmed.isEmpty {
                res = try await runtime.fetchList(
                    scriptFile: "radio.webox.js",
                    filters: ["region": selectedRegion, "tag": selectedTag],
                    surface: "browse",
                    settings: ["country": "CN"]
                )
            } else {
                res = try await runtime.search(
                    scriptFile: "radio.webox.js",
                    query: trimmed,
                    settings: ["country": "CN"]
                )
            }
            stations = res.items
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func playStation(_ station: MediaItem) {
        Task {
            do {
                let res = try await runtime.fetchPlay(
                    scriptFile: "radio.webox.js",
                    contentId: station.id,
                    episodeId: station.id,
                    settings: ["country": "CN"]
                )
                guard let source = res.sources.first,
                      let url = URL(string: source.url) else {
                    HapticManager.shared.trigger(.error)
                    return
                }
                let media = NowPlayingMedia(
                    id: station.id,
                    title: station.title,
                    subtitle: station.subtitle ?? "实时广播",
                    artworkURL: station.poster,
                    streamURL: url,
                    isVideo: false,
                    isLive: true
                )
                player.play(media: media)
            } catch {
                errorMessage = error.localizedDescription
                HapticManager.shared.trigger(.error)
            }
        }
    }
}
