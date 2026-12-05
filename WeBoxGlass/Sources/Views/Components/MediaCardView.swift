import SwiftUI

struct MediaPosterCard: View {
    let item: MediaItem
    var aspectRatio: CGFloat = 1.0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottomLeading) {
                AsyncImage(
                    url: URL(string: item.poster ?? ""),
                    transaction: Transaction(animation: nil)
                ) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    case .failure, .empty:
                        ZStack {
                            LinearGradient(
                                colors: [
                                    Color.cyan.opacity(0.25),
                                    Color.indigo.opacity(0.35)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            Image(systemName: item.kind == .live ? "antenna.radiowaves.left.and.right" : "waveform")
                                .font(.title2)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    @unknown default:
                        Color.white.opacity(0.08)
                    }
                }
                .aspectRatio(aspectRatio, contentMode: .fill)
                .clipped()

                if item.kind == .live {
                    Text("LIVE")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.cyan.opacity(0.6), lineWidth: 0.8))
                        .padding(8)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                if let sub = item.subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 6)
        }
        .padding(8)
        .liquidGlass(cornerRadius: 20, tint: .white, tintOpacity: 0.05, shadowRadius: 0, interactive: false)
    }
}

struct GlassSectionHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.title2.bold())
                .foregroundStyle(.white)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.65))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
