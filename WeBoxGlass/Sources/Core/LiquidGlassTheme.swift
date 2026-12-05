import SwiftUI

// MARK: - Ambient Liquid Background (GPU-Cached, Zero Per-Frame Blur)

struct LiquidAmbientBackground: View {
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

            // Soft RadialGradients naturally diffuse without expensive offscreen Gaussian blur passes
            GeometryReader { geo in
                ZStack {
                    RadialGradient(
                        colors: [
                            Color(red: 0.22, green: 0.62, blue: 1.0).opacity(0.28),
                            Color(red: 0.22, green: 0.62, blue: 1.0).opacity(0.06),
                            .clear
                        ],
                        center: UnitPoint(x: 0.22, y: 0.16),
                        startRadius: 10,
                        endRadius: geo.size.width * 0.72
                    )

                    RadialGradient(
                        colors: [
                            Color(red: 0.55, green: 0.34, blue: 0.98).opacity(0.22),
                            Color(red: 0.55, green: 0.34, blue: 0.98).opacity(0.05),
                            .clear
                        ],
                        center: UnitPoint(x: 0.82, y: 0.44),
                        startRadius: 10,
                        endRadius: geo.size.width * 0.68
                    )

                    RadialGradient(
                        colors: [
                            Color(red: 0.12, green: 0.85, blue: 0.82).opacity(0.16),
                            .clear
                        ],
                        center: UnitPoint(x: 0.30, y: 0.82),
                        startRadius: 10,
                        endRadius: geo.size.width * 0.62
                    )
                }
            }
        }
        .drawingGroup(opaque: true)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - Liquid Glass Surface Modifier

struct LiquidGlassModifier: ViewModifier {
    var cornerRadius: CGFloat = 22
    var tint: Color = .white
    var tintOpacity: Double = 0.06
    var borderOpacity: Double = 0.34
    var shadowRadius: CGFloat = 12
    var interactive: Bool = false

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            let glass: Glass = interactive
                ? .regular.tint(tint.opacity(tintOpacity * 2.0)).interactive()
                : .regular.tint(tint.opacity(tintOpacity * 1.8))
            content
                .glassEffect(
                    glass,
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
                    shape.fill(.ultraThinMaterial)

                    shape.fill(
                        LinearGradient(
                            colors: [
                                tint.opacity(tintOpacity + 0.05),
                                tint.opacity(tintOpacity * 0.3),
                                Color.white.opacity(0.015)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(borderOpacity),
                                Color.white.opacity(borderOpacity * 0.25),
                                Color.white.opacity(0.06),
                                Color.white.opacity(borderOpacity * 0.42)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                }
            }
            .clipShape(shape)
            .shadow(color: shadowRadius > 0 ? .black.opacity(0.22) : .clear, radius: shadowRadius, x: 0, y: 6)
    }
}

struct LiquidGlassCapsuleModifier: ViewModifier {
    var tint: Color = .white
    var tintOpacity: Double = 0.08
    var interactive: Bool = true

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            let glass: Glass = interactive
                ? .regular.tint(tint.opacity(tintOpacity * 2.0)).interactive()
                : .regular.tint(tint.opacity(tintOpacity * 1.8))
            content
                .glassEffect(glass, in: Capsule())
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
            .shadow(color: .black.opacity(0.22), radius: 10, x: 0, y: 5)
    }
}

extension View {
    func liquidGlass(
        cornerRadius: CGFloat = 22,
        tint: Color = .white,
        tintOpacity: Double = 0.06,
        borderOpacity: Double = 0.34,
        shadowRadius: CGFloat = 12,
        interactive: Bool = false
    ) -> some View {
        modifier(
            LiquidGlassModifier(
                cornerRadius: cornerRadius,
                tint: tint,
                tintOpacity: tintOpacity,
                borderOpacity: borderOpacity,
                shadowRadius: shadowRadius,
                interactive: interactive
            )
        )
    }

    func liquidGlassCapsule(
        tint: Color = .white,
        tintOpacity: Double = 0.08,
        interactive: Bool = true
    ) -> some View {
        modifier(
            LiquidGlassCapsuleModifier(
                tint: tint,
                tintOpacity: tintOpacity,
                interactive: interactive
            )
        )
    }
}
