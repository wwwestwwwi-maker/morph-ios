import SwiftUI

// MARK: - Dot-matrix font (drawn, no external font)

enum DotFont {
    static let glyphs: [Character: [String]] = [
        "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        "3": ["#####", "...#.", "..#..", "...#.", "....#", "#...#", ".###."],
        "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
        "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        "6": ["..#..", ".#...", "#....", "####.", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
        "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", ".####", "....#", "...#.", "..#.."],
        ":": [".....", "..#..", "..#..", ".....", "..#..", "..#..", "....."],
        ".": [".....", ".....", ".....", ".....", ".....", "..#..", "..#.."],
        "-": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
        "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
        "/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
        "%": ["##..#", "##.#.", "....#", "...#.", "..#..", ".#...", "#..##"],
        " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
        "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
        "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
        "C": [".####", "#....", "#....", "#....", "#....", "#....", ".####"],
        "D": ["###..", "#..#.", "#...#", "#...#", "#...#", "#..#.", "###.."],
        "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
        "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
        "G": [".####", "#....", "#....", "#.###", "#...#", "#...#", ".###."],
        "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
        "I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "J": ["..###", "...#.", "...#.", "...#.", "...#.", "#..#.", ".##.."],
        "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
        "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
        "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
        "N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
        "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
        "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
        "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
        "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
        "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
        "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
        "W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
        "X": ["#...#", ".#.#.", "..#..", "..#..", "..#..", ".#.#.", "#...#"],
        "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
        "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    ]
    static func rows(for ch: Character) -> [String] {
        if let rows = glyphs[ch] { return rows }
        return glyphs[" "] ?? []
    }
}

struct DotText: View {
    let text: String
    var dot: CGFloat = 5
    var color: Color = .white
    var dimColor: Color? = nil
    var tracking: CGFloat = 1.6

    private var chars: [Character] { Array(text.uppercased()) }
    private var step: CGFloat { dot * 1.55 }
    private var glyphW: CGFloat { step * 4 + dot }
    private var width: CGFloat {
        guard !chars.isEmpty else { return 0 }
        return glyphW * CGFloat(chars.count) + step * tracking * CGFloat(chars.count - 1)
    }
    private var height: CGFloat { step * 6 + dot }

    var body: some View {
        Canvas { ctx, _ in
            for (i, ch) in chars.enumerated() {
                let rows = DotFont.rows(for: ch)
                let ox = CGFloat(i) * (glyphW + step * tracking)
                for (r, row) in rows.enumerated() {
                    for (c, cell) in row.enumerated() {
                        let rect = CGRect(x: ox + CGFloat(c) * step,
                                          y: CGFloat(r) * step,
                                          width: dot, height: dot)
                        if cell == "#" {
                            ctx.fill(Path(ellipseIn: rect), with: .color(color))
                        } else if let dim = dimColor {
                            ctx.fill(Path(ellipseIn: rect), with: .color(dim))
                        }
                    }
                }
            }
        }
        .frame(width: width, height: height)
        .accessibilityLabel(text)
    }
}

/// Dot text that always fits maxWidth (no minimum dot size, so it never overflows).
struct FitDotText: View {
    let text: String
    var maxWidth: CGFloat
    var maxHeight: CGFloat? = nil
    var color: Color = .white
    var dimColor: Color? = nil

    private var dot: CGFloat {
        let n = max(1, text.count)
        let units = 7.2 * CGFloat(n) + 2.48 * CGFloat(n - 1)
        var result = maxWidth / units
        if let maxHeight = maxHeight {
            // height = dot * (1.55 * 6 + 1) = dot * 10.3
            result = min(result, maxHeight / 10.3)
        }
        return result
    }
    var body: some View {
        DotText(text: text, dot: dot, color: color, dimColor: dimColor)
    }
}

// MARK: - Glyph dot ring

struct DotRing: View {
    var progress: Double
    var dots: Int = 60
    var color: Color = .white
    var dimColor: Color = Color.white.opacity(0.14)
    var red: Color = Color(red: 0.85, green: 0.10, blue: 0.14)

    var body: some View {
        Canvas { ctx, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2 - 8
            let lit = Int((progress.clamped01 * Double(dots)).rounded())
            for i in 0..<dots {
                let angle = -Double.pi / 2 + Double(i) / Double(dots) * 2 * Double.pi
                let x = center.x + CGFloat(cos(angle)) * radius
                let y = center.y + CGFloat(sin(angle)) * radius
                let isTip = lit > 0 && i == lit - 1
                let d: CGFloat = isTip ? 10 : 6
                let rect = CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)
                let c: Color = isTip ? red : (i < lit ? color : dimColor)
                ctx.fill(Path(ellipseIn: rect), with: .color(c))
            }
        }
    }
}

// MARK: - Morphing blob (Material 3 Expressive)

struct BlobShape: Shape {
    var phase: Double = 0
    var wobble: Double = 0.10
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let base = min(rect.width, rect.height) / 2
        let steps = 72
        for i in 0...steps {
            let t = Double(i) / Double(steps) * 2 * Double.pi
            let r = base * (1.0 - wobble
                            + wobble * sin(3 * t + phase)
                            + wobble * 0.6 * cos(5 * t - phase * 1.3))
            let p = CGPoint(x: center.x + CGFloat(cos(t) * r),
                            y: center.y + CGFloat(sin(t) * r))
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Card

struct MorphCard<Content: View>: View {
    let theme: MorphTheme
    var radius: CGFloat? = nil
    var fill: Color? = nil
    var padding: CGFloat = 18
    @ViewBuilder var content: () -> Content

    var body: some View {
        let r = radius ?? theme.cardRadius
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(fill ?? theme.surfaceContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .stroke(theme.line, lineWidth: theme.isNothing ? 1 : 0)
            )
    }
}

// MARK: - Titles & labels

struct ScreenTitle: View {
    let theme: MorphTheme
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                if theme.isNothing {
                    Circle().fill(theme.red).frame(width: 8, height: 8)
                }
                Text(theme.label(title))
                    .font(theme.titleFont(theme.isNothing ? 26 : 32))
                    .tracking(theme.isNothing ? 2 : 0)
                    .foregroundStyle(theme.text)
            }
            if let subtitle = subtitle {
                Text(theme.label(subtitle))
                    .font(theme.bodyFont(13, weight: .medium))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SectionTitle: View {
    let theme: MorphTheme
    let title: String
    var icon: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if theme.isNothing {
                Circle().fill(theme.red).frame(width: 6, height: 6)
            } else if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(theme.accent)
            }
            Text(theme.label(title))
                .font(theme.bodyFont(theme.isNothing ? 12 : 17, weight: .bold))
                .tracking(theme.isNothing ? 2 : 0)
                .foregroundStyle(theme.isNothing ? theme.muted : theme.text)
            Spacer()
        }
    }
}

// MARK: - Buttons & chips

struct PrimaryButton: View {
    let theme: MorphTheme
    let title: String
    var icon: String? = nil
    var filled: Bool = true
    let haptics: Bool
    let action: () -> Void

    var body: some View {
        Button {
            morphHaptic(enabled: haptics)
            action()
        } label: {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon).font(.system(size: 16, weight: .bold))
                }
                Text(theme.label(title))
                    .font(theme.bodyFont(16, weight: .bold))
                    .tracking(theme.labelTracking)
            }
            .foregroundStyle(filled ? theme.onPrimary : theme.onSecondaryContainer)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                    .fill(filled ? theme.primary : theme.secondaryContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                    .stroke(theme.line, lineWidth: theme.isNothing && !filled ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
    }
}

struct MorphChip: View {
    let theme: MorphTheme
    let title: String
    var icon: String? = nil
    let selected: Bool
    let haptics: Bool
    let action: () -> Void

    var body: some View {
        Button {
            morphHapticSelection(enabled: haptics)
            action()
        } label: {
            HStack(spacing: 6) {
                if selected && !theme.isNothing {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .heavy))
                } else if let icon = icon {
                    Image(systemName: icon).font(.system(size: 13, weight: .bold))
                }
                Text(theme.label(title))
                    .font(theme.bodyFont(14, weight: .bold))
                    .tracking(theme.labelTracking)
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? theme.onSecondaryContainer : theme.onSurfaceVariant)
            .padding(.horizontal, 16)
            .frame(height: 42)
            .background(
                RoundedRectangle(cornerRadius: theme.chipRadius, style: .continuous)
                    .fill(selected ? theme.secondaryContainer : theme.surfaceContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.chipRadius, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing && !selected ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
    }
}

struct CircleIconButton: View {
    let theme: MorphTheme
    let icon: String
    var filled: Bool = false
    let haptics: Bool
    let action: () -> Void

    var body: some View {
        Button {
            morphHaptic(enabled: haptics)
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(filled ? theme.onPrimaryContainer : theme.text)
                .frame(width: 48, height: 48)
                .background(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24, style: .continuous)
                        .fill(filled ? theme.primaryContainer : theme.surfaceContainerHigh)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24, style: .continuous)
                        .stroke(theme.line, lineWidth: theme.isNothing && !filled ? 1 : 0)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - The hero style switch

struct StyleToggle: View {
    let theme: MorphTheme
    @Binding var style: AppStyle
    let haptics: Bool

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AppStyle.allCases, id: \.self) { option in
                let selected = style == option
                Button {
                    morphHaptic(enabled: haptics, style: .heavy)
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                        style = option
                    }
                } label: {
                    VStack(spacing: 6) {
                        preview(for: option, selected: selected)
                            .frame(height: 44)
                        Text(option.title)
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .lineLimit(1)
                        Text(option.subtitle.uppercased())
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .tracking(1.5)
                            .opacity(0.75)
                    }
                    .foregroundStyle(selected ? theme.onPrimaryContainer : theme.text)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26, style: .continuous)
                            .fill(selected ? theme.secondaryContainer : theme.surfaceContainer)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26, style: .continuous)
                            .stroke(theme.line, lineWidth: theme.isNothing && !selected ? 1 : 0)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private func preview(for option: AppStyle, selected: Bool) -> some View {
        if option == .material {
            ZStack {
                ExpressiveShape(kind: .cookie)
                    .fill(selected ? theme.primary : theme.seed)
                    .frame(width: 52, height: 44)
                ExpressiveShape(kind: .clover)
                    .fill(selected ? theme.tertiary : theme.tertiaryContainer)
                    .frame(width: 34, height: 30)
                    .offset(x: 16, y: 8)
            }
        } else {
            ZStack {
                DotRing(progress: 0.72, dots: 24,
                        color: selected ? theme.onAccent : theme.text,
                        dimColor: (selected ? theme.onAccent : theme.text).opacity(0.18),
                        red: theme.red)
                    .frame(width: 46, height: 46)
                Circle().fill(theme.red).frame(width: 7, height: 7)
            }
        }
    }
}

// MARK: - Accent picker

struct AccentPicker: View {
    let theme: MorphTheme
    @Binding var accent: AccentChoice
    let haptics: Bool

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 12) {
            ForEach(AccentChoice.allCases, id: \.self) { choice in
                let selected = accent == choice
                Button {
                    morphHapticSelection(enabled: haptics)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                        accent = choice
                    }
                } label: {
                    VStack(spacing: 6) {
                        ZStack {
                            ExpressiveShape(kind: .cookie).fill(choice.color)
                                .frame(width: selected ? 46 : 38, height: selected ? 46 : 38)
                            if selected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 16, weight: .heavy))
                                    .foregroundStyle(Color.black.opacity(0.75))
                            }
                        }
                        .frame(height: 48)
                        Text(choice.title)
                            .font(theme.bodyFont(11, weight: selected ? .bold : .medium))
                            .foregroundStyle(selected ? theme.text : theme.muted)
                            .lineLimit(1)
                    }
                    .frame(width: 64)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 2)
        }
    }
}

// MARK: - Empty state

struct EmptyState: View {
    let theme: MorphTheme
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            if theme.isNothing {
                DotRing(progress: 0.0, dots: 28, color: theme.text,
                        dimColor: theme.faint, red: theme.red)
                    .frame(width: 72, height: 72)
            } else {
                ZStack {
                    ExpressiveShape(kind: theme.heroShapeKind)
                        .fill(theme.primaryContainer)
                        .frame(width: 84, height: 84)
                    Image(systemName: icon)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(theme.onPrimaryContainer)
                }
            }
            Text(theme.label(title))
                .font(theme.bodyFont(16, weight: .bold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.text)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(theme.bodyFont(13))
                .foregroundStyle(theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}
