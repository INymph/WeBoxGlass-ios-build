import SwiftUI

enum AppTab: String, CaseIterable, Identifiable {
    case video = "影视"
    case podcasts = "播客"
    case radio = "电台"
    case settings = "设置"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .video: return "play.rectangle.on.rectangle.fill"
        case .podcasts: return "mic.fill"
        case .radio: return "dot.radiowaves.left.and.right"
        case .settings: return "slider.horizontal.3"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var player: PlayerManager
    @State private var selectedTab: AppTab = .podcasts

    var body: some View {
        ZStack(alignment: .bottom) {
            LiquidAmbientBackground()

            NavigationStack {
                Group {
                    switch selectedTab {
                    case .video:
                        VideoSourcesView()
                    case .podcasts:
                        PodcastsView()
                    case .radio:
                        RadioView()
                    case .settings:
                        SettingsView()
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
            }

            // Floating Mini Player + Liquid Glass Tab Bar
            VStack(spacing: 10) {
                GlassMiniPlayerBar()
                    .padding(.horizontal, 16)

                floatingTabBar
                    .padding(.horizontal, 20)
            }
            .padding(.bottom, 8)
        }
        .sheet(isPresented: $player.isFullPlayerPresented) {
            GlassFullPlayerSheet()
                .presentationDetents([.large])
                .presentationDragIndicator(.hidden)
        }
    }

    private var floatingTabBar: some View {
        HStack(spacing: 6) {
            ForEach(AppTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 17, weight: isSelected ? .semibold : .regular))
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    }
                    .foregroundStyle(isSelected ? .cyan : .white.opacity(0.68))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.cyan.opacity(0.16))
                                .overlay(
                                    Capsule().strokeBorder(Color.cyan.opacity(0.42), lineWidth: 0.8)
                                )
                        }
                    }
                }
                .buttonStyle(LiquidGlassButtonStyle(haptic: .selection, scaleAmount: 0.94))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .liquidGlassCapsule(tint: .white, tintOpacity: 0.1)
    }
}
