import SwiftUI

// MARK: - Material 3 Expressive shapes
// Cookie / clover / flower / bun are scalloped radial outlines (the
// signature M3 Expressive shape family); arch / semicircle / pill /
// diamond are the geometric members. All drawn as smooth paths.

enum ExpressiveShapeKind: String, CaseIterable {
    case cookie, clover, pill, arch, semicircle, diamond, flower, bun, blob, squircle

    var title: String {
        switch self {
        case .cookie: return "Печенька"
        case .clover: return "Клевер"
        case .pill: return "Пилюля"
        case .arch: return "Арка"
        case .semicircle: return "Полукруг"
        case .diamond: return "Ромб"
        case .flower: return "Цветок"
        case .bun: return "Булочка"
        case .blob: return "Блоб"
        case .squircle: return "Сквиркл"
        }
    }
}

struct ExpressiveShape: Shape {
    var kind: ExpressiveShapeKind
    var phase: Double = 0

    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }

    func path(in rect: CGRect) -> Path {
        switch kind {
        case .pill:
            return Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) / 2)
        case .squircle:
            return Path(roundedRect: rect,
                        cornerRadius: min(rect.width, rect.height) * 0.36)
        case .diamond:
            var p = Path()
            let r = min(rect.width, rect.height) * 0.10
            let top = CGPoint(x: rect.midX, y: rect.minY)
            let right = CGPoint(x: rect.maxX, y: rect.midY)
            let bottom = CGPoint(x: rect.midX, y: rect.maxY)
            let left = CGPoint(x: rect.minX, y: rect.midY)
            p.move(to: CGPoint(x: top.x - r, y: top.y + r))
            p.addQuadCurve(to: CGPoint(x: top.x + r, y: top.y + r), control: top)
            p.addLine(to: CGPoint(x: right.x - r, y: right.y - r))
            p.addQuadCurve(to: CGPoint(x: right.x - r, y: right.y + r), control: right)
            p.addLine(to: CGPoint(x: bottom.x + r, y: bottom.y - r))
            p.addQuadCurve(to: CGPoint(x: bottom.x - r, y: bottom.y - r), control: bottom)
            p.addLine(to: CGPoint(x: left.x + r, y: left.y + r))
            p.addQuadCurve(to: CGPoint(x: left.x + r, y: left.y - r), control: left)
            p.closeSubpath()
            return p
        case .arch:
            var p = Path()
            let radius = rect.width / 2
            p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
            p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + radius),
                     radius: radius,
                     startAngle: .degrees(180), endAngle: .degrees(0),
                     clockwise: false)
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.closeSubpath()
            return p
        case .semicircle:
            var p = Path()
            let radius = min(rect.width, rect.height * 2) / 2
            let cy = rect.midY + radius / 2
            p.move(to: CGPoint(x: rect.midX - radius, y: cy))
            p.addArc(center: CGPoint(x: rect.midX, y: cy),
                     radius: radius,
                     startAngle: .degrees(180), endAngle: .degrees(0),
                     clockwise: false)
            p.closeSubpath()
            return p
        case .cookie:
            return scallop(in: rect, lobes: 12, depth: 0.055)
        case .clover:
            return scallop(in: rect, lobes: 4, depth: 0.16)
        case .flower:
            return scallop(in: rect, lobes: 8, depth: 0.13)
        case .bun:
            return scallop(in: rect, lobes: 6, depth: 0.09)
        case .blob:
            return BlobShape(phase: phase, wobble: 0.12).path(in: rect)
        }
    }

    /// Smooth scalloped outline: radius modulated by cos(lobes * t),
    /// sampled densely so edges read as curves, not polygons.
    private func scallop(in rect: CGRect, lobes: Int, depth: Double) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let base = min(rect.width, rect.height) / 2
        let steps = 144
        for i in 0...steps {
            let t = Double(i) / Double(steps) * 2 * Double.pi
            let r = base * (1.0 - depth + depth * cos(Double(lobes) * t + phase))
            let point = CGPoint(x: center.x + CGFloat(cos(t) * r),
                                y: center.y + CGFloat(sin(t) * r))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

/// Icon inside an expressive shape container (Material) or a squared
/// outline tile with a red dot (Nothing).
struct ShapeBadge: View {
    let theme: MorphTheme
    var kind: ExpressiveShapeKind = .cookie
    let icon: String
    var fill: Color? = nil
    var fg: Color? = nil
    var size: CGFloat = 48

    var body: some View {
        ZStack {
            if theme.isNothing {
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .stroke(theme.line, lineWidth: theme.isNothing ? 1 : 0)
                    .background(
                        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                            .fill(fill ?? theme.surface2)
                    )
                Circle().fill(theme.red)
                    .frame(width: 5, height: 5)
                    .offset(x: size * 0.30, y: -size * 0.30)
            } else {
                ExpressiveShape(kind: kind)
                    .fill(fill ?? theme.primaryContainer)
            }
            Image(systemName: icon)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(fg ?? (theme.isNothing ? theme.text
                                        : theme.onPrimaryContainer))
        }
        .frame(width: size, height: size)
    }
}
