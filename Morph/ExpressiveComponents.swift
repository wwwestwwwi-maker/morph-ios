import SwiftUI

// MARK: - Wavy progress (M3 Expressive signature)

struct WavyProgress: View {
    let theme: MorphTheme
    var progress: Double
    var color: Color? = nil
    var height: CGFloat = 14

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let track = color ?? theme.primary
                let filled = size.width * CGFloat(progress.clamped01)
                // Remaining track: straight line with stop dot.
                if filled < size.width - 2 {
                    var rest = Path()
                    rest.move(to: CGPoint(x: filled + 6, y: size.height / 2))
                    rest.addLine(to: CGPoint(x: size.width - 4, y: size.height / 2))
                    ctx.stroke(rest, with: .color(theme.surfaceContainerHighest),
                               style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    let dot = CGRect(x: size.width - 6, y: size.height / 2 - 3,
                                     width: 6, height: 6)
                    ctx.fill(Path(ellipseIn: dot), with: .color(track))
                }
                // Active track: sine wave, amplitude eases out near 100%.
                if filled > 4 {
                    let amp: CGFloat = min(4.5, height / 2 - 2) * CGFloat(1 - progress.clamped01 * 0.55)
                    var wave = Path()
                    let steps = max(8, Int(filled / 3))
                    for i in 0...steps {
                        let x = filled * CGFloat(i) / CGFloat(steps)
                        let y = size.height / 2
                            + CGFloat(sin(Double(x) / 9.0 + t * 6)) * amp
                        if i == 0 {
                            wave.move(to: CGPoint(x: x, y: y))
                        } else {
                            wave.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                    ctx.stroke(wave, with: .color(track),
                               style: StrokeStyle(lineWidth: 4, lineCap: .round))
                }
            }
        }
        .frame(height: height)
        .accessibilityLabel("Прогресс \(Int(progress.clamped01 * 100)) процентов")
    }
}

// MARK: - Expressive loading indicator (morphing shapes)

struct ExpressiveLoading: View {
    let theme: MorphTheme
    var size: CGFloat = 56

    private let kinds: [ExpressiveShapeKind] = [.cookie, .clover, .flower, .bun, .diamond]

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
                * max(0.25, theme.animSpeed)
            let index = Int(t / 0.55) % kinds.count
            let frac = (t / 0.55).truncatingRemainder(dividingBy: 1)
            let scale = 0.82 + 0.18 * sin(frac * Double.pi)
            ZStack {
                if theme.isNothing {
                    DotRing(progress: frac, dots: 24, color: theme.text,
                            dimColor: theme.faint, red: theme.red)
                        .frame(width: size, height: size)
                } else {
                    ExpressiveShape(kind: kinds[index], phase: t * 0.8)
                        .fill(theme.primaryContainer)
                        .frame(width: size, height: size)
                        .scaleEffect(scale)
                        .rotationEffect(.degrees(t * 24))
                    Circle().fill(theme.primary)
                        .frame(width: size * 0.16, height: size * 0.16)
                }
            }
            .frame(width: size, height: size)
        }
        .accessibilityLabel("Загрузка")
    }
}

// MARK: - Thick M3 slider with stop indicators

struct MorphSlider: View {
    let theme: MorphTheme
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double? = nil

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let frac = ((value - range.lowerBound)
                        / max(0.0001, range.upperBound - range.lowerBound)).clamped01
            ZStack(alignment: .leading) {
                Capsule().fill(theme.surfaceContainerHighest)
                    .frame(height: theme.isNothing ? 6 : 16)
                Capsule().fill(theme.isNothing ? theme.text : theme.primary)
                    .frame(width: max(16, width * CGFloat(frac)),
                           height: theme.isNothing ? 6 : 16)
                if let step = step, step > 0 {
                    let count = Int((range.upperBound - range.lowerBound) / step)
                    if count >= 2 && count <= 24 {
                        ForEach(0...count, id: \.self) { i in
                            let x = width * CGFloat(i) / CGFloat(count)
                            Circle()
                                .fill(Double(i) / Double(count) <= frac
                                      ? theme.onPrimary : theme.outline)
                                .frame(width: 4, height: 4)
                                .offset(x: x - 2)
                        }
                    }
                }
                // Thumb: tall pill with a gap from the active track (M3).
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(theme.isNothing ? theme.red : theme.primary)
                    .frame(width: 5, height: theme.isNothing ? 22 : 34)
                    .offset(x: min(max(0, width * CGFloat(frac) - 2.5), width - 5))
            }
            .frame(height: 36)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let f = (Double(drag.location.x / max(1, width))).clamped01
                        var next = range.lowerBound
                            + f * (range.upperBound - range.lowerBound)
                        if let step = step, step > 0 {
                            next = (next / step).rounded() * step
                        }
                        value = min(range.upperBound, max(range.lowerBound, next))
                    }
            )
        }
        .frame(height: 36)
        .accessibilityValue("\(Int(value))")
    }
}

// MARK: - Switch with icon in thumb

struct MorphSwitch: View {
    let theme: MorphTheme
    @Binding var isOn: Bool
    var icon: String? = nil

    var body: some View {
        Button {
            withAnimation(theme.bouncySpring) { isOn.toggle() }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? theme.primary : theme.surfaceContainerHighest)
                    .overlay(
                        Capsule().stroke(isOn ? Color.clear : theme.outline,
                                         lineWidth: 2)
                    )
                    .frame(width: 56, height: 34)
                ZStack {
                    Circle()
                        .fill(isOn ? theme.onPrimary : theme.outline)
                        .frame(width: isOn ? 26 : 18, height: isOn ? 26 : 18)
                    if let icon = icon {
                        Image(systemName: isOn ? icon : "xmark")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(isOn ? theme.primary
                                             : theme.surfaceContainerHighest)
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOn ? "Включено" : "Выключено")
    }
}

// MARK: - Segmented buttons (connected, M3)

struct SegmentedControl: View {
    let theme: MorphTheme
    let options: [String]
    @Binding var selection: Int
    var haptics: Bool = true

    var body: some View {
        HStack(spacing: theme.isNothing ? 6 : 2) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, title in
                let selected = selection == index
                Button {
                    morphHapticSelection(enabled: haptics)
                    withAnimation(theme.spring) { selection = index }
                } label: {
                    HStack(spacing: 5) {
                        if selected && !theme.isNothing {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .heavy))
                        }
                        Text(theme.label(title))
                            .font(theme.bodyFont(13, weight: .bold))
                            .tracking(theme.labelTracking)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected
                                     ? theme.onSecondaryContainer
                                     : theme.onSurfaceVariant)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        RoundedRectangle(
                            cornerRadius: theme.isNothing ? 12
                                : (selected ? 21 : 12),
                            style: .continuous)
                            .fill(selected ? theme.secondaryContainer
                                  : theme.surfaceContainer)
                    )
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: theme.isNothing ? 12
                                : (selected ? 21 : 12),
                            style: .continuous)
                            .stroke(theme.outlineVariant,
                                    lineWidth: selected ? 0 : 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Connected button group (expressive: selected grows)

struct ConnectedButtonGroup: View {
    let theme: MorphTheme
    let items: [(icon: String, title: String)]
    @Binding var selection: Int
    var haptics: Bool = true

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let selected = selection == index
                Button {
                    morphHaptic(enabled: haptics, style: .light)
                    withAnimation(theme.bouncySpring) { selection = index }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: item.icon)
                            .font(.system(size: 15, weight: .bold))
                        if selected || theme.isNothing {
                            Text(theme.label(item.title))
                                .font(theme.bodyFont(13, weight: .bold))
                                .tracking(theme.labelTracking)
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(selected ? theme.onPrimary
                                     : theme.onSurfaceVariant)
                    .padding(.horizontal, selected ? 18 : 14)
                    .frame(height: 48)
                    .background(
                        RoundedRectangle(
                            cornerRadius: selected ? 24 : 14,
                            style: .continuous)
                            .fill(selected ? theme.primary
                                  : theme.surfaceContainerHigh)
                    )
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - FAB with expanding menu

struct FABMenu: View {
    let theme: MorphTheme
    var icon: String = "plus"
    let items: [(icon: String, title: String)]
    var haptics: Bool = true
    let action: (Int) -> Void

    @State private var open = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            if open {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    Button {
                        morphHaptic(enabled: haptics)
                        withAnimation(theme.spring) { open = false }
                        action(index)
                    } label: {
                        HStack(spacing: 10) {
                            Text(theme.label(item.title))
                                .font(theme.bodyFont(14, weight: .bold))
                                .tracking(theme.labelTracking)
                            ShapeBadge(theme: theme,
                                       kind: .cookie,
                                       icon: item.icon,
                                       fill: theme.tertiaryContainer,
                                       fg: theme.onTertiaryContainer,
                                       size: 44)
                        }
                        .foregroundStyle(theme.text)
                        .padding(.leading, 16)
                        .padding(.trailing, 6)
                        .frame(height: 56)
                        .background(
                            Capsule().fill(theme.surfaceContainerHigh)
                        )
                        .overlay(Capsule().stroke(theme.line, lineWidth: theme.isNothing ? 1 : 0))
                        .shadow(color: Color.black.opacity(0.18),
                                radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            Button {
                morphHaptic(enabled: haptics, style: .heavy)
                withAnimation(theme.bouncySpring) { open.toggle() }
            } label: {
                ZStack {
                    if theme.isNothing {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(theme.text)
                    } else {
                        ExpressiveShape(kind: open ? .clover : .squircle)
                            .fill(theme.primaryContainer)
                    }
                    Image(systemName: icon)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(theme.isNothing ? theme.bg
                                         : theme.onPrimaryContainer)
                        .rotationEffect(.degrees(open ? 45 : 0))
                }
                .frame(width: 64, height: 64)
                .shadow(color: Color.black.opacity(0.22), radius: 12, y: 5)
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Pill search bar (M3)

struct SearchPill: View {
    let theme: MorphTheme
    @Binding var text: String
    var placeholder: String = "Поиск"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(theme.onSurfaceVariant)
            TextField(theme.label(placeholder), text: $text)
                .font(theme.bodyFont(16))
                .foregroundStyle(theme.text)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.muted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 56)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28,
                             style: .continuous)
                .fill(theme.surfaceContainerHigh)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28,
                             style: .continuous)
                .stroke(theme.line, lineWidth: theme.isNothing ? 1 : 0)
        )
    }
}

// MARK: - Stat card with expressive badge

struct StatCard: View {
    let theme: MorphTheme
    let icon: String
    let title: String
    let value: String
    var subtitle: String? = nil
    var kind: ExpressiveShapeKind = .cookie

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ShapeBadge(theme: theme, kind: kind, icon: icon, size: 44)
            if theme.isNothing {
                FitDotText(text: value, maxWidth: 120, maxHeight: 34,
                           color: theme.text, dimColor: theme.faint)
            } else {
                Text(value)
                    .font(theme.displayFont(30))
                    .tracking(-0.5)
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.label(title))
                    .font(theme.bodyFont(13, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(theme.bodyFont(12))
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                .fill(theme.surfaceContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                .stroke(theme.line, lineWidth: theme.isNothing ? 1 : 0)
        )
    }
}

// MARK: - Split button

struct SplitButton: View {
    let theme: MorphTheme
    let title: String
    var icon: String? = nil
    let menuItems: [String]
    var haptics: Bool = true
    let action: () -> Void
    let menuAction: (Int) -> Void

    var body: some View {
        HStack(spacing: 3) {
            Button {
                morphHaptic(enabled: haptics)
                action()
            } label: {
                HStack(spacing: 8) {
                    if let icon = icon {
                        Image(systemName: icon)
                            .font(.system(size: 16, weight: .bold))
                    }
                    Text(theme.label(title))
                        .font(theme.bodyFont(15, weight: .bold))
                        .tracking(theme.labelTracking)
                }
                .foregroundStyle(theme.onPrimary)
                .padding(.horizontal, 22)
                .frame(height: 52)
                .background(
                    UnevenRoundedRectangle(
                        topLeadingRadius: 26, bottomLeadingRadius: 26,
                        bottomTrailingRadius: 10, topTrailingRadius: 10,
                        style: .continuous)
                        .fill(theme.primary)
                )
            }
            .buttonStyle(.plain)
            Menu {
                ForEach(Array(menuItems.enumerated()), id: \.offset) { index, item in
                    Button(item) { menuAction(index) }
                }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(theme.onPrimary)
                    .frame(width: 46, height: 52)
                    .background(
                        UnevenRoundedRectangle(
                            topLeadingRadius: 10, bottomLeadingRadius: 10,
                            bottomTrailingRadius: 26, topTrailingRadius: 26,
                            style: .continuous)
                            .fill(theme.primary)
                    )
            }
        }
    }
}
