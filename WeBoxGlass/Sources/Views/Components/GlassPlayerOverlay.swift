import SwiftUI
import AVKit

struct GlassMiniPlayerBar: View {
    @EnvironmentObject private var player: PlayerManager

    var body: some View {
        if let media = player.currentMedia {
            HStack(spacing: 12) {
                AsyncImage(url: URL(string: media.artworkURL ?? "")) { phase in
                    switch phase {
                    case .success(let img):
                        img.resizable().scaledToFill()
                    default:
                        ZStack {
                            Color.cyan.opacity(0.25)
                            Image(systemName: media.isVideo ? "film" : "waveform")
                                .foregroundStyle(.white)
                        }
                    }
                }
                .frame(width: 42, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(media.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(player.isBuffering ? "正在缓冲…" : media.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    player.togglePlayPause()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.white.opacity(0.14), in: Circle())
                }
                .buttonStyle(LiquidGlassButtonStyle(haptic: .medium))

                Button {
                    player.stop()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.bold())
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .liquidGlassCapsule(tint: .cyan, tintOpacity: 0.12)
            .onTapGesture {
                HapticManager.shared.trigger(.soft)
                player.isFullPlayerPresented = true
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

struct GlassFullPlayerSheet: View {
    @EnvironmentObject private var player: PlayerManager
    @Environment(\.dismiss) private var dismiss

    private let rates: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]

    var body: some View {
        ZStack {
            LiquidAmbientBackground()

            if let media = player.currentMedia {
                VStack(spacing: 22) {
                    Capsule()
                        .fill(Color.white.opacity(0.35))
                        .frame(width: 42, height: 5)
                        .padding(.top, 10)

                    if media.isVideo {
                        VideoPlayer(player: player.player)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                            )
                            .frame(maxHeight: 280)
                            .padding(.horizontal, 16)
                    } else {
                        AsyncImage(url: URL(string: media.artworkURL ?? "")) { phase in
                            switch phase {
                            case .success(let img):
                                img.resizable().scaledToFill()
                            default:
                                ZStack {
                                    LinearGradient(
                                        colors: [.cyan.opacity(0.35), .indigo.opacity(0.5)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                    Image(systemName: media.isLive ? "antenna.radiowaves.left.and.right" : "headphones")
                                        .font(.system(size: 64))
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                            }
                        }
                        .frame(width: 240, height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 30, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.32), lineWidth: 1.2)
                        )
                        .shadow(color: .cyan.opacity(player.isPlaying ? 0.25 : 0.08), radius: 30, y: 12)
                        .scaleEffect(player.isPlaying ? 1.0 : 0.94)
                        .animation(.spring(response: 0.45, dampingFraction: 0.72), value: player.isPlaying)
                    }

                    VStack(spacing: 6) {
                        Text(media.title)
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)

                        Text(media.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.7))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 24)

                    if let err = player.errorMessage {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.red.opacity(0.9))
                            .padding(.horizontal)
                    }

                    if !media.isLive && player.duration > 0 {
                        VStack(spacing: 6) {
                            Slider(
                                value: Binding(
                                    get: { player.currentTime },
                                    set: { player.seek(to: $0) }
                                ),
                                in: 0...max(player.duration, 1)
                            )
                            .tint(.cyan)

                            HStack {
                                Text(formatTime(player.currentTime))
                                Spacer()
                                Text(formatTime(player.duration))
                            }
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.65))
                        }
                        .padding(.horizontal, 24)
                    } else if media.isLive {
                        Text("正在直播")
                            .font(.caption.bold())
                            .foregroundStyle(.cyan)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .liquidGlassCapsule(tint: .cyan)
                    }

                    // Transport Controls
                    HStack(spacing: 32) {
                        Button {
                            player.skip(by: -15)
                        } label: {
                            Image(systemName: "gobackward.15")
                                .font(.title2)
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .liquidGlassCapsule()
                        }
                        .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
                        .disabled(media.isLive)
                        .opacity(media.isLive ? 0.35 : 1)

                        Button {
                            player.togglePlayPause()
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.title)
                                .foregroundStyle(.black)
                                .frame(width: 74, height: 74)
                                .background(Color.cyan, in: Circle())
                                .shadow(color: .cyan.opacity(0.45), radius: 18, y: 6)
                        }
                        .buttonStyle(LiquidGlassButtonStyle(haptic: .heavy))

                        Button {
                            player.skip(by: 15)
                        } label: {
                            Image(systemName: "goforward.15")
                                .font(.title2)
                                .foregroundStyle(.white)
                                .frame(width: 52, height: 52)
                                .liquidGlassCapsule()
                        }
                        .buttonStyle(LiquidGlassButtonStyle(haptic: .light))
                        .disabled(media.isLive)
                        .opacity(media.isLive ? 0.35 : 1)
                    }

                    // Playback speed pills
                    if !media.isLive {
                        HStack(spacing: 8) {
                            ForEach(rates, id: \.self) { r in
                                Button {
                                    player.setRate(r)
                                } label: {
                                    Text(String(format: "%.2gx", r))
                                        .font(.caption.bold())
                                        .foregroundStyle(player.playbackRate == r ? .black : .white.opacity(0.85))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(
                                            player.playbackRate == r ? Color.cyan : Color.white.opacity(0.08),
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(LiquidGlassButtonStyle(haptic: .selection))
                            }
                        }
                        .padding(6)
                        .liquidGlassCapsule()
                    }

                    Spacer()
                }
            }
        }
    }

    private func formatTime(_ sec: Double) -> String {
        guard sec.isFinite && sec >= 0 else { return "00:00" }
        let total = Int(sec)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}
