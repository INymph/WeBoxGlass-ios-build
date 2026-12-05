import SwiftUI
import UIKit

enum HapticStyle {
    case light
    case soft
    case medium
    case rigid
    case heavy
    case selection
    case success
    case warning
    case error
}

@MainActor
final class HapticManager: ObservableObject {
    static let shared = HapticManager()

    @AppStorage("webox_haptics_enabled") var isEnabled: Bool = true
    @AppStorage("webox_haptics_intensity") var intensity: Double = 0.85

    private let lightGen = UIImpactFeedbackGenerator(style: .light)
    private let softGen = UIImpactFeedbackGenerator(style: .soft)
    private let mediumGen = UIImpactFeedbackGenerator(style: .medium)
    private let rigidGen = UIImpactFeedbackGenerator(style: .rigid)
    private let heavyGen = UIImpactFeedbackGenerator(style: .heavy)
    private let selectionGen = UISelectionFeedbackGenerator()
    private let notificationGen = UINotificationFeedbackGenerator()

    private init() {
        prepareAll()
    }

    func prepareAll() {
        lightGen.prepare()
        softGen.prepare()
        mediumGen.prepare()
        selectionGen.prepare()
        notificationGen.prepare()
    }

    func trigger(_ style: HapticStyle) {
        guard isEnabled else { return }
        let clamped = CGFloat(min(max(intensity, 0.25), 1.0))

        switch style {
        case .light:
            lightGen.impactOccurred(intensity: clamped)
            lightGen.prepare()
        case .soft:
            softGen.impactOccurred(intensity: clamped)
            softGen.prepare()
        case .medium:
            mediumGen.impactOccurred(intensity: clamped)
            mediumGen.prepare()
        case .rigid:
            rigidGen.impactOccurred(intensity: clamped)
            rigidGen.prepare()
        case .heavy:
            heavyGen.impactOccurred(intensity: clamped)
            heavyGen.prepare()
        case .selection:
            selectionGen.selectionChanged()
            selectionGen.prepare()
        case .success:
            notificationGen.notificationOccurred(.success)
            notificationGen.prepare()
        case .warning:
            notificationGen.notificationOccurred(.warning)
            notificationGen.prepare()
        case .error:
            notificationGen.notificationOccurred(.error)
            notificationGen.prepare()
        }
    }
}

// MARK: - Global UIKit Control Swizzling for Universal Haptics

enum GlobalHapticSwizzler {
    private static var hasSwizzled = false

    static func installIfNeeded() {
        guard !hasSwizzled else { return }
        hasSwizzled = true

        let originalSelector = #selector(UIControl.sendAction(_:to:for:))
        let swizzledSelector = #selector(UIControl.webox_sendAction(_:to:for:))

        guard let originalMethod = class_getInstanceMethod(UIControl.self, originalSelector),
              let swizzledMethod = class_getInstanceMethod(UIControl.self, swizzledSelector) else {
            return
        }
        method_exchangeImplementations(originalMethod, swizzledMethod)
    }
}

private extension UIControl {
    @objc func webox_sendAction(_ action: Selector, to target: Any?, for event: UIEvent?) {
        // Trigger subtle haptic for UIKit controls without spawning async Task overhead
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                if self is UISwitch {
                    HapticManager.shared.trigger(.medium)
                } else if self is UISegmentedControl {
                    HapticManager.shared.trigger(.selection)
                } else if self is UISlider {
                    if event?.allTouches?.first?.phase == .ended {
                        HapticManager.shared.trigger(.light)
                    }
                } else {
                    HapticManager.shared.trigger(.light)
                }
            }
        }
        webox_sendAction(action, to: target, for: event)
    }
}

// MARK: - SwiftUI Haptic Modifiers & ButtonStyle

struct HapticTapModifier: ViewModifier {
    let style: HapticStyle

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            TapGesture().onEnded {
                HapticManager.shared.trigger(style)
            }
        )
    }
}

extension View {
    func hapticTap(_ style: HapticStyle = .light) -> some View {
        modifier(HapticTapModifier(style: style))
    }
}

struct LiquidGlassButtonStyle: ButtonStyle {
    var haptic: HapticStyle = .light
    var scaleAmount: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scaleAmount : 1.0)
            .brightness(configuration.isPressed ? 0.06 : 0.0)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { isPressed in
                if isPressed {
                    HapticManager.shared.trigger(haptic)
                }
            }
    }
}
