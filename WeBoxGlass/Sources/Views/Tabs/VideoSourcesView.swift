import SwiftUI
import UniformTypeIdentifiers

struct VideoSourcesView: View {
    @EnvironmentObject private var sourceStore: SourceStore
    @EnvironmentObject private var player: PlayerManager

    @State private var streamURLText: String = ""
    @State private var streamTitleText: String = ""
    @State private var isImportingScript = false
    @State private var isImportingMedia = false
    @State private var importError: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                GlassSectionHeader(title: "影视与串流", subtitle: "网络串流直连 · 本地媒体 · WeBox 扩展脚本")

                directStreamCard

                customScriptsCard

                if !sourceStore.streamHistory.isEmpty {
                    historyCard
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 140)
        }
        .fileImporter(
            isPresented: $isImportingScript,
            allowedContentTypes: [UTType.javaScript, UTType.sourceCode, UTType.plainText],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    do {
                        try sourceStore.importScript(from: url)
                        importError = nil
                    } catch {
                        importError = error.localizedDescription
                        HapticManager.shared.trigger(.error)
                    }
                }
            case .failure(let err):
                importError = err.localizedDescription
                HapticManager.shared.trigger(.error)
            }
        }
        .fileImporter(
            isPresented: $isImportingMedia,
            allowedContentTypes: [.movie, .video, .audio, .mpeg4Movie, .mp3],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                _ = url.startAccessingSecurityScopedResource()
                let isVideo = !url.pathExtension.lowercased().contains("mp3")
                    && !url.pathExtension.lowercased().contains("m4a")
                    && !url.pathExtension.lowercased().contains("aac")
                let media = NowPlayingMedia(
                    id: url.absoluteString,
                    title: url.deletingPathExtension().lastPathComponent,
                    subtitle: "本地文件",
                    artworkURL: nil,
                    streamURL: url,
                    isVideo: isVideo,
                    isLive: false
                )
                player.play(media: media)
            }
        }
    }

    private var directStreamCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("串流 / 本地播放", systemImage: "play.tv.fill")
                .font(.headline)
                .foregroundStyle(.white)

            TextField("输入 M3U8 / MP4 / 音频直链地址…", text: $streamURLText)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            TextField("自定义标题（可选）", text: $streamTitleText)
                .textFieldStyle(.plain)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            HStack(spacing: 10) {
                Button {
                    playDirectURL()
                } label: {
                    Label("立即播放", systemImage: "play.fill")
                        .font(.subheadline.bold())
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Color.cyan, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(LiquidGlassButtonStyle(haptic: .heavy))

                Button {
                    isImportingMedia = true
                } label: {
                    Label("本地文件", systemImage: "folder.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .liquidGlass(cornerRadius: 14, tint: .white, tintOpacity: 0.08)
                }
                .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
            }
        }
        .padding(16)
        .liquidGlass(cornerRadius: 24, tint: .cyan, tintOpacity: 0.07)
    }

    private var customScriptsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("WeBox 扩展脚本", systemImage: "puzzlepiece.extension.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    isImportingScript = true
                } label: {
                    Label("导入 .js", systemImage: "plus")
                        .font(.caption.bold())
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.cyan, in: Capsule())
                }
                .buttonStyle(LiquidGlassButtonStyle(haptic: .medium))
            }

            if let importError {
                Text(importError)
                    .font(.caption)
                    .foregroundStyle(.red.opacity(0.9))
            }

            if sourceStore.customScripts.isEmpty {
                Text("暂未导入自定义影视脚本。可点击右上角导入 `.webox.js` / `.js` 脚本文件，或直接使用上方串流直连播放。")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.vertical, 6)
            } else {
                ForEach(sourceStore.customScripts) { script in
                    NavigationLink {
                        ScriptBrowserView(script: script)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "doc.text.fill")
                                .font(.title3)
                                .foregroundStyle(.cyan)
                                .frame(width: 36, height: 36)
                                .background(Color.cyan.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(script.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Text(script.fileName)
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.6))
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .padding(12)
                        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
                    .contextMenu {
                        Button(role: .destructive) {
                            sourceStore.removeScript(script)
                        } label: {
                            Label("移除脚本", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .padding(16)
        .liquidGlass(cornerRadius: 24)
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("最近串流", systemImage: "clock.arrow.circlepath")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button("清空") {
                    sourceStore.clearHistory()
                }
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
                .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
            }

            ForEach(sourceStore.streamHistory) { entry in
                Button {
                    if let url = URL(string: entry.urlString) {
                        player.play(
                            media: NowPlayingMedia(
                                id: entry.id.uuidString,
                                title: entry.title,
                                subtitle: "最近播放",
                                artworkURL: nil,
                                streamURL: url,
                                isVideo: entry.isVideo,
                                isLive: entry.urlString.lowercased().contains(".m3u8")
                            )
                        )
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: entry.isVideo ? "film" : "waveform")
                            .foregroundStyle(.cyan)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title)
                                .font(.subheadline)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(entry.urlString)
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.55))
                                .lineLimit(1)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(LiquidGlassButtonStyle(haptic: .medium))
            }
        }
        .padding(16)
        .liquidGlass(cornerRadius: 24)
    }

    private func playDirectURL() {
        let trimmed = streamURLText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme != nil else {
            HapticManager.shared.trigger(.error)
            return
        }
        let lower = trimmed.lowercased()
        let isAudio = lower.hasSuffix(".mp3") || lower.hasSuffix(".m4a") || lower.hasSuffix(".aac") || lower.hasSuffix(".flac")
        let isVideo = !isAudio
        let title = streamTitleText.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayTitle = title.isEmpty ? (url.lastPathComponent.isEmpty ? url.host ?? "网络串流" : url.lastPathComponent) : title

        sourceStore.recordStream(title: displayTitle, urlString: trimmed, isVideo: isVideo)
        player.play(
            media: NowPlayingMedia(
                id: trimmed,
                title: displayTitle,
                subtitle: url.host ?? "直连串流",
                artworkURL: nil,
                streamURL: url,
                isVideo: isVideo,
                isLive: lower.contains(".m3u8")
            )
        )
    }
}

struct ScriptBrowserView: View {
    let script: InstalledScriptSource

    @State private var items: [MediaItem] = []
    @State private var searchText: String = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let runtime = WeBoxJSRuntime()
    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        ZStack {
            LiquidAmbientBackground()

            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.white.opacity(0.65))
                        TextField("在 \(script.name) 中搜索…", text: $searchText)
                            .textFieldStyle(.plain)
                            .foregroundStyle(.white)
                            .submitLabel(.search)
                            .onSubmit { Task { await load() } }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .liquidGlassCapsule()

                    if isLoading && items.isEmpty {
                        ProgressView("正在加载脚本内容…")
                            .tint(.cyan)
                            .padding(.top, 48)
                    } else if let errorMessage, items.isEmpty {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .padding()
                            .liquidGlass(cornerRadius: 18)
                    } else {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(items) { item in
                                NavigationLink {
                                    MediaDetailView(item: item, scriptFile: script.fileName, isVideo: true)
                                } label: {
                                    MediaPosterCard(item: item, aspectRatio: 0.72)
                                }
                                .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 120)
            }
        }
        .navigationTitle(script.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if items.isEmpty { await load() }
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let res = trimmed.isEmpty
                ? try await runtime.fetchList(scriptFile: script.fileName, surface: "browse")
                : try await runtime.search(scriptFile: script.fileName, query: trimmed)
            items = res.items
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}
