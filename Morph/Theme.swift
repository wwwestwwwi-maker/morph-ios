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
    case mint, violet, coral, amber, blue, pink, teal, lime

    var title: String {
        switch self {
        case .mint: return "Мята"
        case .violet: return "Фиолет"
        case .coral: return "Коралл"
        case .amber: return "Янтарь"
        case .blue: return "Синий"
        case .pink: return "Розовый"
        case .teal: return "Бирюза"
        case .lime: return "Лайм"
        }
    }
    /// Seed colour the whole Material 3 tonal palette is derived from.
    var color: Color {
        switch self {
        case .mint: return Color(red: 0.10, green: 0.85, blue: 0.58)
        case .violet: return Color(red: 0.48, green: 0.32, blue: 0.98)
        case .coral: return Color(red: 0.98, green: 0.36, blue: 0.30)
        case .amber: return Color(red: 0.98, green: 0.64, blue: 0.08)
        case .blue: return Color(red: 0.12, green: 0.48, blue: 0.98)
        case .pink: return Color(red: 0.96, green: 0.30, blue: 0.62)
        case .teal: return Color(red: 0.05, green: 0.72, blue: 0.72)
        case .lime: return Color(red: 0.55, green: 0.85, blue: 0.15)
        }
    }
    var secondary: Color {
        switch self {
        case .mint: return Color(red: 0.15, green: 0.68, blue: 0.98)
        case .violet: return Color(red: 0.96, green: 0.36, blue: 0.80)
        case .coral: return Color(red: 0.98, green: 0.68, blue: 0.15)
        case .amber: return Color(red: 0.98, green: 0.38, blue: 0.32)
        case .blue: return Color(red: 0.45, green: 0.36, blue: 0.98)
        case .pink: return Color(red: 0.55, green: 0.36, blue: 0.98)
        case .teal: return Color(red: 0.15, green: 0.85, blue: 0.55)
        case .lime: return Color(red: 0.10, green: 0.78, blue: 0.65)
        }
    }
}

/// Bindings to the persisted preferences (@AppStorage in the root view).
struct Prefs {
    var style: Binding<AppStyle>
    var accent: Binding<AccentChoice>
    var dark: Binding<Bool>
    var haptics: Binding<Bool>
    var customAccentHex: Binding<String>
    var useCustomAccent: Binding<Bool>
    var shapeStyle: Binding<Int>
    var animSpeed: Binding<Double>
}

// MARK: - Colour helpers (HSL tonal palettes, like Material You)

struct HSL {
    var h: Double // 0...360
    var s: Double // 0...1
    var l: Double // 0...1
}

func rgbToHSL(r: Double, g: Double, b: Double) -> HSL {
    let mx = max(r, max(g, b))
    let mn = min(r, min(g, b))
    let l = (mx + mn) / 2
    if mx == mn { return HSL(h: 0, s: 0, l: l) }
    let d = mx - mn
    let s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn)
    var h: Double
    if mx == r {
        h = (g - b) / d + (g < b ? 6 : 0)
    } else if mx == g {
        h = (b - r) / d + 2
    } else {
        h = (r - g) / d + 4
    }
    return HSL(h: h * 60, s: s, l: l)
}

func hslColor(h: Double, s: Double, l: Double) -> Color {
    let hue = ((h.truncatingRemainder(dividingBy: 360)) + 360)
        .truncatingRemainder(dividingBy: 360) / 360
    let sat = min(1, max(0, s))
    let lig = min(1, max(0, l))
    if sat == 0 { return Color(red: lig, green: lig, blue: lig) }
    let q = lig < 0.5 ? lig * (1 + sat) : lig + sat - lig * sat
    let p = 2 * lig - q
    func channel(_ t0: Double) -> Double {
        var t = t0
        if t < 0 { t += 1 }
        if t > 1 { t -= 1 }
        if t < 1.0 / 6 { return p + (q - p) * 6 * t }
        if t < 1.0 / 2 { return q }
        if t < 2.0 / 3 { return p + (q - p) * (2.0 / 3 - t) * 6 }
        return p
    }
    return Color(red: channel(hue + 1.0 / 3),
                 green: channel(hue),
                 blue: channel(hue - 1.0 / 3))
}

extension Color {
    init(morphHex: String) {
        var text = morphHex.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("#") { text.removeFirst() }
        var value: UInt64 = 0
        Scanner(string: text).scanHexInt64(&value)
        if text.count == 6 {
            self = Color(red: Double((value >> 16) & 0xFF) / 255,
                         green: Double((value >> 8) & 0xFF) / 255,
                         blue: Double(value & 0xFF) / 255)
        } else {
            self = Color(red: 0.10, green: 0.85, blue: 0.58)
        }
    }
    var morphHexString: String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X",
                      Int((min(1,max(0,r)) * 255).rounded()),
                      Int((min(1,max(0,g)) * 255).rounded()),
                      Int((min(1,max(0,b)) * 255).rounded()))
    }
    var morphHSL: HSL {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return rgbToHSL(r: Double(r), g: Double(g), b: Double(b))
    }
}

// MARK: - Resolved theme (every screen reads only this)

struct MorphTheme {
    let style: AppStyle
    let accentChoice: AccentChoice
    let dark: Bool
    var customHex: String? = nil
    var shapeStyle: Int = 0
    var animSpeed: Double = 1.0

    var isNothing: Bool { style == .nothing }
    var isMaterial: Bool { style == .material }

    /// Seed colour: custom picker colour wins over the preset.
    var seed: Color {
        if let hex = customHex, !hex.isEmpty { return Color(morphHex: hex) }
        return accentChoice.color
    }
    private var seedHSL: HSL { seed.morphHSL }
    private var hue: Double { seedHSL.h }
    /// Material You keeps chroma strong for primary, muted for secondary,
    /// hue-rotated for tertiary, barely tinted for neutrals.
    private func tone(_ hueShift: Double, _ satScale: Double, _ tone: Double) -> Color {
        let s = min(0.92, max(0.04, seedHSL.s * satScale))
        return hslColor(h: hue + hueShift, s: s, l: tone / 100)
    }
    private func neutral(_ tone: Double) -> Color {
        hslColor(h: hue, s: dark ? 0.10 : 0.14, l: tone / 100)
    }
    private func neutralVariant(_ tone: Double) -> Color {
        hslColor(h: hue, s: dark ? 0.16 : 0.20, l: tone / 100)
    }

    // MARK: Material 3 colour roles
    var primary: Color {
        if isNothing { return dark ? .white : .black }
        return tone(0, 0.85, dark ? 80 : 40)
    }
    var onPrimary: Color {
        if isNothing { return dark ? .black : .white }
        return tone(0, 0.85, dark ? 20 : 100)
    }
    var primaryContainer: Color {
        if isNothing { return surface2 }
        return tone(0, 0.75, dark ? 30 : 90)
    }
    var onPrimaryContainer: Color {
        if isNothing { return text }
        return tone(0, 0.80, dark ? 90 : 10)
    }
    var secondary: Color {
        if isNothing { return red }
        return tone(0, 0.32, dark ? 80 : 40)
    }
    var onSecondary: Color {
        if isNothing { return .white }
        return tone(0, 0.32, dark ? 20 : 100)
    }
    var secondaryContainer: Color {
        if isNothing { return surface2 }
        return tone(0, 0.30, dark ? 30 : 90)
    }
    var onSecondaryContainer: Color {
        if isNothing { return text }
        return tone(0, 0.35, dark ? 90 : 10)
    }
    var tertiary: Color {
        if isNothing { return text }
        return tone(60, 0.55, dark ? 80 : 40)
    }
    var onTertiary: Color {
        if isNothing { return dark ? .black : .white }
        return tone(60, 0.55, dark ? 20 : 100)
    }
    var tertiaryContainer: Color {
        if isNothing { return surface2 }
        return tone(60, 0.48, dark ? 30 : 90)
    }
    var onTertiaryContainer: Color {
        if isNothing { return text }
        return tone(60, 0.52, dark ? 90 : 10)
    }
    var surfaceContainerLowest: Color {
        if isNothing { return bg }
        return neutral(dark ? 4 : 100)
    }
    var surfaceContainerLow: Color {
        if isNothing { return surface }
        return neutral(dark ? 10 : 96)
    }
    var surfaceContainer: Color {
        if isNothing { return surface }
        return neutral(dark ? 12 : 94)
    }
    var surfaceContainerHigh: Color {
        if isNothing { return surface2 }
        return neutral(dark ? 17 : 92)
    }
    var surfaceContainerHighest: Color {
        if isNothing { return surface2 }
        return neutral(dark ? 22 : 90)
    }
    var onSurface: Color {
        if isNothing { return text }
        return neutral(dark ? 90 : 10)
    }
    var onSurfaceVariant: Color {
        if isNothing { return muted }
        return neutralVariant(dark ? 80 : 30)
    }
    var outline: Color {
        if isNothing { return faint }
        return neutralVariant(dark ? 60 : 50)
    }
    var outlineVariant: Color {
        if isNothing { return faint }
        return neutralVariant(dark ? 30 : 80)
    }
    var errorColor: Color {
        if isNothing { return red }
        return hslColor(h: 4, s: 0.72, l: dark ? 0.80 : 0.40)
    }
    var errorContainer: Color {
        if isNothing { return surface2 }
        return hslColor(h: 4, s: 0.60, l: dark ? 0.30 : 0.90)
    }
    var onErrorContainer: Color {
        if isNothing { return red }
        return hslColor(h: 4, s: 0.65, l: dark ? 0.90 : 0.10)
    }
    var inverseSurface: Color {
        if isNothing { return dark ? .white : .black }
        return neutral(dark ? 90 : 20)
    }
    var inverseOnSurface: Color {
        if isNothing { return dark ? .black : .white }
        return neutral(dark ? 20 : 95)
    }
    var inversePrimary: Color {
        if isNothing { return red }
        return tone(0, 0.85, dark ? 40 : 80)
    }
    var scrim: Color { Color.black.opacity(0.45) }

    // MARK: v1 aliases (kept so every screen shares one palette)
    var bg: Color {
        if isNothing {
            return dark ? Color.black : Color(red: 0.96, green: 0.96, blue: 0.95)
        }
        return neutral(dark ? 6 : 98)
    }
    var surface: Color {
        if isNothing {
            return dark ? Color(red: 0.08, green: 0.08, blue: 0.08) : Color.white
        }
        return neutral(dark ? 12 : 94)
    }
    var surface2: Color {
        if isNothing {
            return dark ? Color(red: 0.15, green: 0.15, blue: 0.15)
                        : Color(red: 0.90, green: 0.90, blue: 0.89)
        }
        return neutral(dark ? 22 : 90)
    }
    var text: Color {
        if isNothing { return dark ? Color.white : Color.black }
        return neutral(dark ? 90 : 10)
    }
    var muted: Color {
        if isNothing {
            return dark ? Color(red: 0.58, green: 0.58, blue: 0.58)
                        : Color(red: 0.42, green: 0.42, blue: 0.42)
        }
        return neutralVariant(dark ? 80 : 30)
    }
    var faint: Color {
        if isNothing {
            return dark ? Color.white.opacity(0.16) : Color.black.opacity(0.14)
        }
        return neutralVariant(dark ? 30 : 80)
    }
    var line: Color {
        if isNothing {
            return dark ? Color.white.opacity(0.16) : Color.black.opacity(0.12)
        }
        return neutralVariant(dark ? 30 : 80).opacity(0.85)
    }
    var accent: Color { primary }
    var accent2: Color { tertiary }
    var onAccent: Color { onPrimary }
    var red: Color { Color(red: 0.85, green: 0.10, blue: 0.14) }
    var danger: Color { errorColor }

    var cardRadius: CGFloat { isNothing ? 20 : 28 }
    var bigRadius: CGFloat { isNothing ? 24 : 36 }
    var chipRadius: CGFloat { isNothing ? 14 : 999 }

    /// Expressive shape family chosen in settings (Material only).
    var heroShapeKind: ExpressiveShapeKind {
        switch shapeStyle {
        case 1: return .clover
        case 2: return .flower
        case 3: return .blob
        case 4: return .diamond
        default: return .cookie
        }
    }

    func titleFont(_ size: CGFloat) -> Font {
        if isNothing {
            return .system(size: size, weight: .semibold, design: .monospaced)
        }
        return .system(size: size, weight: .heavy, design: .rounded)
    }
    func displayFont(_ size: CGFloat) -> Font {
        if isNothing {
            return .system(size: size, weight: .bold, design: .monospaced)
        }
        return .system(size: size, weight: .black, design: .rounded)
    }
    func bodyFont(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if isNothing {
            return .system(size: size, weight: weight, design: .monospaced)
        }
        return .system(size: size, weight: weight, design: .rounded)
    }
    func label(_ s: String) -> String {
        isNothing ? s.uppercased() : s
    }
    var labelTracking: CGFloat { isNothing ? 1.6 : 0 }

    /// Spring scaled by the user's animation-speed setting.
    var spring: Animation {
        .spring(response: 0.45 / max(0.25, animSpeed), dampingFraction: 0.78)
    }
    var bouncySpring: Animation {
        .spring(response: 0.5 / max(0.25, animSpeed), dampingFraction: 0.62)
    }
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
