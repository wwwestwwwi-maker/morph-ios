import SwiftUI
import UIKit

// MARK: - Design language

enum AppStyle: String, CaseIterable {
    case material
    case nothing

    var title: String {
        switch self {
        case .material: return "Material 3"
        case .nothing: return "Nothing UI"
        }
    }
    var subtitle: String {
        switch self {
        case .material: return "Expressive"
        case .nothing: return "Dot Matrix"
        }
    }
    var icon: String {
        switch self {
        case .material: return "circle.hexagongrid.fill"
        case .nothing: return "circle.grid.3x3.fill"
        }
    }
}

enum AccentChoice: String, CaseIterable {
    case mint, violet, coral, amber, blue

    var title: String {
        switch self {
        case .mint: return "Мята"
        case .violet: return "Фиолет"
        case .coral: return "Коралл"
        case .amber: return "Янтарь"
        case .blue: return "Синий"
        }
    }
    var color: Color {
        switch self {
        case .mint: return Color(red: 0.20, green: 0.95, blue: 0.70)
        case .violet: return Color(red: 0.65, green: 0.45, blue: 1.00)
        case .coral: return Color(red: 1.00, green: 0.45, blue: 0.42)
        case .amber: return Color(red: 1.00, green: 0.72, blue: 0.20)
        case .blue: return Color(red: 0.30, green: 0.62, blue: 1.00)
        }
    }
    var secondary: Color {
        switch self {
        case .mint: return Color(red: 0.25, green: 0.75, blue: 1.00)
        case .violet: return Color(red: 1.00, green: 0.45, blue: 0.85)
        case .coral: return Color(red: 1.00, green: 0.72, blue: 0.25)
        case .amber: return Color(red: 1.00, green: 0.45, blue: 0.42)
        case .blue: return Color(red: 0.55, green: 0.45, blue: 1.00)
        }
    }
}

/// Bindings to the persisted preferences (@AppStorage in the root view).
struct Prefs {
    var style: Binding<AppStyle>
    var accent: Binding<AccentChoice>
    var dark: Binding<Bool>
    var haptics: Binding<Bool>
}

// MARK: - Resolved theme (every screen reads only this)

struct MorphTheme {
    let style: AppStyle
    let accentChoice: AccentChoice
    let dark: Bool

    var isNothing: Bool { style == .nothing }
    var isMaterial: Bool { style == .material }

    var bg: Color {
        if isNothing {
            return dark ? Color.black : Color(red: 0.96, green: 0.96, blue: 0.95)
        }
        return dark ? Color(red: 0.07, green: 0.08, blue: 0.11)
                    : Color(red: 0.95, green: 0.96, blue: 0.98)
    }
    var surface: Color {
        if isNothing {
            return dark ? Color(red: 0.08, green: 0.08, blue: 0.08) : Color.white
        }
        return dark ? Color(red: 0.13, green: 0.14, blue: 0.19) : Color.white
    }
    var surface2: Color {
        if isNothing {
            return dark ? Color(red: 0.15, green: 0.15, blue: 0.15)
                        : Color(red: 0.90, green: 0.90, blue: 0.89)
        }
        return dark ? Color(red: 0.19, green: 0.20, blue: 0.27)
                    : Color(red: 0.90, green: 0.92, blue: 0.96)
    }
    var text: Color {
        if isNothing { return dark ? Color.white : Color.black }
        return dark ? Color.white : Color(red: 0.08, green: 0.09, blue: 0.14)
    }
    var muted: Color {
        if isNothing {
            return dark ? Color(red: 0.58, green: 0.58, blue: 0.58)
                        : Color(red: 0.42, green: 0.42, blue: 0.42)
        }
        return dark ? Color(red: 0.68, green: 0.70, blue: 0.78)
                    : Color(red: 0.40, green: 0.43, blue: 0.52)
    }
    var faint: Color {
        if isNothing {
            return dark ? Color.white.opacity(0.16) : Color.black.opacity(0.14)
        }
        return dark ? Color.white.opacity(0.14) : Color.black.opacity(0.10)
    }
    var line: Color {
        if isNothing {
            return dark ? Color.white.opacity(0.16) : Color.black.opacity(0.12)
        }
        return accent.opacity(dark ? 0.22 : 0.18)
    }
    /// Main accent: user colour in Material, white/black in Nothing.
    var accent: Color {
        if isNothing { return dark ? Color.white : Color.black }
        return accentChoice.color
    }
    var accent2: Color {
        if isNothing { return red }
        return accentChoice.secondary
    }
    var onAccent: Color {
        if isNothing { return dark ? Color.black : Color.white }
        return Color(red: 0.05, green: 0.06, blue: 0.09)
    }
    var red: Color { Color(red: 0.85, green: 0.10, blue: 0.14) }
    var danger: Color { isNothing ? red : Color(red: 1.0, green: 0.38, blue: 0.38) }

    var cardRadius: CGFloat { isNothing ? 20 : 30 }
    var bigRadius: CGFloat { isNothing ? 24 : 40 }
    var chipRadius: CGFloat { isNothing ? 14 : 999 }

    func titleFont(_ size: CGFloat) -> Font {
        if isNothing {
            return .system(size: size, weight: .semibold, design: .monospaced)
        }
        return .system(size: size, weight: .heavy, design: .rounded)
    }
    func bodyFont(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if isNothing {
            return .system(size: size, weight: weight, design: .monospaced)
        }
        return .system(size: size, weight: weight, design: .rounded)
    }
    /// Uppercase mono label text in Nothing, normal case in Material.
    func label(_ s: String) -> String {
        isNothing ? s.uppercased() : s
    }
    var labelTracking: CGFloat { isNothing ? 1.6 : 0 }
}

// MARK: - Haptics

func morphHaptic(enabled: Bool, style: UIImpactFeedbackGenerator.FeedbackStyle = .medium) {
    guard enabled else { return }
    UIImpactFeedbackGenerator(style: style).impactOccurred()
}
func morphHapticSuccess(enabled: Bool) {
    guard enabled else { return }
    UINotificationFeedbackGenerator().notificationOccurred(.success)
}
func morphHapticSelection(enabled: Bool) {
    guard enabled else { return }
    UISelectionFeedbackGenerator().selectionChanged()
}

extension Double {
    var clamped01: Double { min(1, max(0, self)) }
}
