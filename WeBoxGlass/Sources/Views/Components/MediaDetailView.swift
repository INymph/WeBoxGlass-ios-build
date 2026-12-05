import SwiftUI

struct MediaDetailView: View {
    let item: MediaItem
    let scriptFile: String
    let isVideo: Bool

    @EnvironmentObject private var player: PlayerManager
    @State private var detail: MediaDetail?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var loadingEpisodeID: String?

    private let runtime = WeBoxJSRuntime()

    var body: some View {
        ZStack {
            LiquidAmbientBackground()

            ScrollView {
                VStack(spacing: 18) {
                    headerCard

                    if isLoading {
                        ProgressView("正在加载内容…")
                            .tint(.cyan)
                            .padding(.top, 36)
                    } else if let errorMessage {
                        errorCard(errorMessage)
                    } else if let detail {
                        if let summary = detail.summary, !summary.isEmpty {
                            Text(summary)
                                .font(.footnote)
                                .foregroundStyle(.white.opacity(0.8))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(16)
                                .liquidGlass(cornerRadius: 20)
                        }

                        ForEach(detail.groups) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(group.name)
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4)

                                ForEach(group.episodes) { episode in
                                    Button {
                                        playEpisode(episode)
                                    } label: {
                                        HStack(spacing: 12) {
                                            ZStack {
                                                Circle()
                                                    .fill(Color.cyan.opacity(0.18))
                                                    .frame(width: 38, height: 38)
                                                if loadingEpisodeID == episode.id {
                                                    ProgressView().tint(.cyan)
                                                } else {
                                                    Image(systemName: "play.fill")
                                                        .font(.subheadline)
                                                        .foregroundStyle(.cyan)
                                                }
                                            }

                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(episode.name)
                                                    .font(.subheadline.weight(.medium))
                                                    .foregroundStyle(.white)
                                                    .lineLimit(2)
                                                    .multilineTextAlignment(.leading)

                                                if let sub = episode.subtitle, !sub.isEmpty {
                                                    Text(sub)
                                                        .font(.caption)
                                                        .foregroundStyle(.white.opacity(0.6))
                                                        .lineLimit(1)
                                                }
                                            }
                                            Spacer()
                                        }
                                        .padding(12)
                                        .liquidGlass(cornerRadius: 16, tint: .white, tintOpacity: 0.04)
                                    }
                                    .buttonStyle(LiquidGlassButtonStyle(haptic: .medium))
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 120)
            }
        }
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadDetail()
        }
    }

    private var headerCard: some View {
        HStack(spacing: 16) {
            AsyncImage(url: URL(string: detail?.poster ?? item.poster ?? "")) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    ZStack {
                        Color.cyan.opacity(0.2)
                        Image(systemName: isVideo ? "film" : "headphones")
                            .font(.title)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                }
            }
            .frame(width: 96, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 6) {
                Text(detail?.title ?? item.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(2)

                if let sub = item.subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                        .lineLimit(2)
                }

                if let firstEp = detail?.groups.first?.episodes.first {
                    Button {
                        playEpisode(firstEp)
                    } label: {
                        Label("立即播放", systemImage: "play.fill")
                            .font(.caption.bold())
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color.cyan, in: Capsule())
                    }
                    .buttonStyle(LiquidGlassButtonStyle(haptic: .heavy))
                    .padding(.top, 4)
                }
            }
            Spacer()
        }
        .padding(14)
        .liquidGlass(cornerRadius: 24, tint: .cyan, tintOpacity: 0.08)
    }

    private func errorCard(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(.orange)
            Text(message)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
            Button("重试") {
                Task { await loadDetail() }
            }
            .buttonStyle(LiquidGlassButtonStyle(haptic: .medium))
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .liquidGlassCapsule(tint: .cyan)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .liquidGlass(cornerRadius: 20)
    }

    private func loadDetail() async {
        isLoading = true
        errorMessage = nil
        do {
            let result = try await runtime.fetchDetail(scriptFile: scriptFile, id: item.id)
            self.detail = result
        } catch {
            self.errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func playEpisode(_ episode: MediaEpisode) {
        loadingEpisodeID = episode.id
        Task {
            defer { loadingEpisodeID = nil }
            do {
                let res = try await runtime.fetchPlay(
                    scriptFile: scriptFile,
                    contentId: item.id,
                    episodeId: episode.id
                )
                guard let source = res.sources.first,
                      let url = URL(string: source.url) else {
                    errorMessage = "未获取到有效播放地址"
                    HapticManager.shared.trigger(.error)
                    return
                }
                let media = NowPlayingMedia(
                    id: episode.id,
                    title: episode.name,
                    subtitle: detail?.title ?? item.title,
                    artworkURL: episode.poster ?? detail?.poster ?? item.poster,
                    streamURL: url,
                    isVideo: isVideo,
                    isLive: item.kind == .live
                )
                player.play(media: media)
            } catch {
                errorMessage = error.localizedDescription
                HapticManager.shared.trigger(.error)
            }
        }
    }
}
