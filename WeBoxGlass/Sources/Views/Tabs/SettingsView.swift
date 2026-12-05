import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var haptics: HapticManager
    @EnvironmentObject private var sourceStore: SourceStore

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                GlassSectionHeader(title: "设置与触感", subtitle: "全局震动反馈 · 液体玻璃视觉引擎")

                // Haptics Card
                VStack(alignment: .leading, spacing: 14) {
                    Label("全局震动反馈", systemImage: "iphone.radiowaves.left.and.right")
                        .font(.headline)
                        .foregroundStyle(.white)

                    Toggle(isOn: $haptics.isEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("启用全局触感反馈")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                            Text("覆盖所有按钮、导航切换、列表点击、滑块与播放器")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                    }
                    .tint(.cyan)

                    if haptics.isEnabled {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("震动强度")
                                    .font(.subheadline)
                                    .foregroundStyle(.white.opacity(0.85))
                                Spacer()
                                Text("\(Int(haptics.intensity * 100))%")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.cyan)
                            }
                            Slider(value: $haptics.intensity, in: 0.3...1.0, step: 0.05)
                                .tint(.cyan)
                        }

                        HStack(spacing: 10) {
                            hapticTestButton("轻触", style: .light)
                            hapticTestButton("选中", style: .selection)
                            hapticTestButton("确认", style: .medium)
                            hapticTestButton("成功", style: .success)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(16)
                .liquidGlass(cornerRadius: 24, tint: .cyan, tintOpacity: 0.08)

                // Liquid Glass Info Card
                VStack(alignment: .leading, spacing: 10) {
                    Label("液体玻璃界面", systemImage: "sparkles")
                        .font(.headline)
                        .foregroundStyle(.white)

                    HStack {
                        Text("当前渲染模式")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer()
                        Text(liquidGlassModeLabel)
                            .font(.caption.bold())
                            .foregroundStyle(.cyan)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .liquidGlassCapsule(tint: .cyan)
                    }

                    Text("iOS 26 及以上自动启用原生 `.glassEffect` 实时折射容器；iOS 16–18 自动启用多层超薄毛玻璃与高光边缘渲染。")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(16)
                .liquidGlass(cornerRadius: 24)

                // Built-in Modules Card
                VStack(alignment: .leading, spacing: 10) {
                    Label("内置模块", systemImage: "shippingbox.fill")
                        .font(.headline)
                        .foregroundStyle(.white)

                    ForEach(sourceStore.builtInAudioSources) { src in
                        HStack {
                            Text(src.name)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                            Spacer()
                            Text("v\(src.version)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .padding(.vertical, 4)
                    }
                }
                .padding(16)
                .liquidGlass(cornerRadius: 24)

                Text("WeBox Glass · 开源重构版 v1.0.0")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.top, 8)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 140)
        }
    }

    private func hapticTestButton(_ title: String, style: HapticStyle) -> some View {
        Button {
            HapticManager.shared.trigger(style)
        } label: {
            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .liquidGlassCapsule()
        }
        .buttonStyle(LiquidGlassButtonStyle(haptic: style))
    }

    private var liquidGlassModeLabel: String {
        if #available(iOS 26.0, *) {
            return "iOS 26 原生 Liquid Glass"
        } else {
            return "多层高光毛玻璃 (兼容模式)"
        }
    }
}
