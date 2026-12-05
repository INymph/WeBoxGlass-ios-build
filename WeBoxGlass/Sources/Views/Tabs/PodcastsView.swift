import SwiftUI

struct PodcastsView: View {
    @State private var items: [MediaItem] = []
    @State private var genres: [FilterOption] = [
        FilterOption(label: "热门榜单", value: "all"),
        FilterOption(label: "技术", value: "1318"),
        FilterOption(label: "社会与文化", value: "1324"),
        FilterOption(label: "商业", value: "1321"),
        FilterOption(label: "喜剧", value: "1303"),
        FilterOption(label: "新闻", value: "1489"),
        FilterOption(label: "音乐", value: "1310")
    ]
    @State private var selectedGenre: String = "all"
    @State private var searchText: String = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let runtime = WeBoxJSRuntime()
    private let columns = [GridItem(.adaptive(minimum: 155), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                GlassSectionHeader(title: "播客", subtitle: "Apple Podcasts 榜单与全网节目搜索")

                searchBar

                genreStrip

                if isLoading && items.isEmpty {
                    ProgressView("正在同步播客榜单…")
                        .tint(.cyan)
                        .padding(.top, 48)
                } else if let errorMessage, items.isEmpty {
                    errorBanner(errorMessage)
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(items) { item in
                            NavigationLink {
                                MediaDetailView(item: item, scriptFile: "podcasts.webox.js", isVideo: false)
                            } label: {
                                MediaPosterCard(item: item, aspectRatio: 1.0)
                            }
                            .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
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
            await loadData()
        }
        .task {
            if items.isEmpty {
                await loadFilters()
                await loadData()
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.white.opacity(0.65))
            TextField("搜索播客节目或关键词…", text: $searchText)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
                .submitLabel(.search)
                .onSubmit {
                    HapticManager.shared.trigger(.selection)
                    Task { await loadData() }
                }
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    Task { await loadData() }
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

    private var genreStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(genres) { opt in
                    let isSelected = selectedGenre == opt.value && searchText.isEmpty
                    Button {
                        searchText = ""
                        selectedGenre = opt.value
                        Task { await loadData() }
                    } label: {
                        Text(opt.label)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.88))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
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

    private func errorBanner(_ message: String) -> some View {
        VStack(spacing: 10) {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
            Button("重新加载") {
                Task { await loadData() }
            }
            .buttonStyle(LiquidGlassButtonStyle(haptic: .medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .liquidGlassCapsule(tint: .cyan)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .liquidGlass(cornerRadius: 20)
    }

    private func loadFilters() async {
        if let defs = try? await runtime.fetchFilters(scriptFile: "podcasts.webox.js"),
           let opts = defs.first?.options, !opts.isEmpty {
            let filtered = opts.filter { $0.value != "feed" }
            if !filtered.isEmpty {
                genres = filtered
            }
        }
    }

    private func loadData() async {
        isLoading = true
        errorMessage = nil
        do {
            let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let res: MediaListResponse
            if trimmed.isEmpty {
                res = try await runtime.fetchList(
                    scriptFile: "podcasts.webox.js",
                    filters: ["genre": selectedGenre],
                    surface: "browse",
                    settings: ["country": "CN"]
                )
            } else {
                res = try await runtime.search(
                    scriptFile: "podcasts.webox.js",
                    query: trimmed,
                    settings: ["country": "CN"]
                )
            }
            items = res.items
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
