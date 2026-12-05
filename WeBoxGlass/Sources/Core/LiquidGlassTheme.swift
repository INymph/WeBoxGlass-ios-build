import SwiftUI

// MARK: - Ambient Liquid Background

struct LiquidAmbientBackground: View {
    @State private var animate = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.04, green: 0.05, blue: 0.10),
                    Color(red: 0.06, green: 0.08, blue: 0.16),
                    Color(red: 0.03, green: 0.04, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Drifting refracted light orbs
            GeometryReader { geo in
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 0.22, green: 0.62, blue: 1.0).opacity(0.32),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 10,
                                endRadius: geo.size.width * 0.55
                            )
                        )
                        .frame(width: geo.size.width * 0.9, height: geo.size.width * 0.9)
                        .offset(
                            x: animate ? -geo.size.width * 0.18 : geo.size.width * 0.15,
                            y: animate ? -geo.size.height * 0.12 : -geo.size.height * 0.04
                        )
                        .blur(radius: 40)

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 0.55, green: 0.34, blue: 0.98).opacity(0.26),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 10,
                                endRadius: geo.size.width * 0.5
                            )
                        )
                        .frame(width: geo.size.width * 0.85, height: geo.size.width * 0.85)
                        .offset(
                            x: animate ? geo.size.width * 0.22 : -geo.size.width * 0.15,
                            y: animate ? geo.size.height * 0.36 : geo.size.height * 0.22
                        )
                        .blur(radius: 48)

                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color(red: 0.12, green: 0.85, blue: 0.82).opacity(0.18),
                                    .clear
                                ],
                                center: .center,
                                startRadius: 10,
                                endRadius: geo.size.width * 0.45
                            )
                        )
                        .frame(width: geo.size.width * 0.75, height: geo.size.width * 0.75)
                        .offset(
                            x: animate ? -geo.size.width * 0.12 : geo.size.width * 0.2,
                            y: animate ? geo.size.height * 0.68 : geo.size.height * 0.55
                        )
                        .blur(radius: 44)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}

// MARK: - Liquid Glass Surface Modifier

struct LiquidGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 22
    var tint: Color = .white
    var tintOpacity: Double = 0.06
    var borderOpacity: Double = 0.36
    var shadowRadius: CGFloat = 18

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    .regular.tint(tint.opacity(tintOpacity * 2.2)).interactive(),
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        } else {
            fallbackGlass(content)
        }
        #else
        fallbackGlass(content)
        #endif
    }

    @ViewBuilder
    private func fallbackGlass(_ content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape
                        .fill(.ultraThinMaterial)

                    shape
                        .fill(
                            LinearGradient(
                                colors: [
                                    tint.opacity(tintOpacity + 0.06),
                                    tint.opacity(tintOpacity * 0.35),
                                    Color.white.opacity(0.02)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    // Subtle top caustic rim
                    shape
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(borderOpacity),
                                    Color.white.opacity(borderOpacity * 0.25),
                                    Color.white.opacity(0.06),
                                    Color.white.opacity(borderOpacity * 0.45)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                }
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(0.28), radius: shadowRadius, x: 0, y: 8)
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    var tint: Color = .white
    var tintOpacity: Double = 0.08

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    .regular.tint(tint.opacity(tintOpacity * 2.0)).interactive(),
                    in: Capsule()
                )
        } else {
            fallbackCapsule(content)
        }
        #else
        fallbackCapsule(content)
        #endif
    }

    @ViewBuilder
    private func fallbackCapsule(_ content: Content) -> some View {
        content
            .background {
                ZStack {
                    Capsule().fill(.ultraThinMaterial)
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    tint.opacity(tintOpacity + 0.06),
                                    tint.opacity(0.02)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.42),
                                    Color.white.opacity(0.10),
                                    Color.white.opacity(0.24)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                }
            }
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.26), radius: 14, x: 0, y: 6)
    }
}

extension View {
    func liquidGlass(
        cornerRadius: CGFloat = 22,
        tint: Color = .white,
        tintOpacity: Double = 0.06,
        borderOpacity: Double = 0.36,
        shadowRadius: CGFloat = 18
    ) -> some View {
        modifier(
            LiquidGlassModifier(
                cornerRadius: cornerRadius,
                tint: tint,
                tintOpacity: tintOpacity,
                borderOpacity: borderOpacity,
                shadowRadius: shadowRadius
            )
        )
    }

    func liquidGlassCapsule(tint: Color = .white, tintOpacity: Double = 0.08) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint, tintOpacity: tintOpacity))
    }
}
