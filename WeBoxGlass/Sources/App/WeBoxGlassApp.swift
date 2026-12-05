import SwiftUI

@main
struct WeBoxGlassApp: App {
    @StateObject private var haptics = HapticManager.shared
    @StateObject private var player = PlayerManager.shared
    @StateObject private var sourceStore = SourceStore.shared

    init() {
        GlobalHapticSwizzler.installIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(haptics)
                .environmentObject(player)
                .environmentObject(sourceStore)
                .preferredColorScheme(.dark)
        }
    }
}
