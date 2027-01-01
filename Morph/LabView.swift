import SwiftUI
import Combine
import AVFoundation
import UIKit

// MARK: - Lab models

private struct LabParticle: Identifiable {
    let id = UUID()
    var pos: CGPoint
    var vel: CGPoint
    var trail: [CGPoint] = []
    var colorIndex: Int
    var life: Double = 1.0
}

private struct LabShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

private struct LabStroke: Identifiable {
    let id = UUID()
    var points: [CGPoint] = []
    var colorIndex: Int
    var width: Double
}

private enum LabWaveform: Int, CaseIterable {
    case sine, square, triangle, saw
    var title: String {
        switch self {
        case .sine: return "Синус"
        case .square: return "Квадрат"
        case .triangle: return "Треугольник"
        case .saw: return "Пила"
        }
    }
}

private enum LabDrum: Int, CaseIterable {
    case kick, hat, snare, clap
    var title: String {
        switch self {
        case .kick: return "Бочка"
        case .hat: return "Хэт"
        case .snare: return "Снейр"
        case .clap: return "Клэп"
        }
    }
    var icon: String {
        switch self {
        case .kick: return "circle.circle.fill"
        case .hat: return "line.3.horizontal"
        case .snare: return "circle.dotted.circle"
        case .clap: return "hands.clap.fill"
        }
    }
}

// MARK: - Lab screen

struct LabView: View {
    let theme: MorphTheme
    let prefs: Prefs

    // Particles
    @State private var particles: [LabParticle] = []
    @State private var particleSpeed: Double = 1.0
    @State private var particleSize: Double = 1.0
    @State private var particleMode: Int = 0 // Орбита/Фейерверк/Дождь/Галактика/Гравитация
    @State private var paletteIndex: Int = 0
    @State private var trailsOn: Bool = true
    @State private var emitterAngle: Double = 0
    @State private var tickCount: Int = 0
    @State private var touchPoint: CGPoint? = nil
    @State private var shareItem: LabShareItem? = nil
    @State private var labVisible: Bool = false

    // Kaleidoscope
    @State private var strokes: [LabStroke] = []
    @State private var currentStroke: LabStroke? = nil
    @State private var symmetry: Int = 6
    @State private var brushColorIndex: Int = 0
    @State private var brushWidth: Double = 5

    // Gradient
    @State private var gradColorA: Color = Color(red: 0.65, green: 0.45, blue: 1.0)
    @State private var gradColorB: Color = Color(red: 0.20, green: 0.95, blue: 0.70)
    @State private var gradAngle: Double = 45
    @State private var gradCopied: String = ""

    // Palette generator
    @State private var seedColor: Color = Color(red: 0.30, green: 0.62, blue: 1.0)
    @State private var swatches: [Color] = []
    @State private var lockedSwatches: [Bool] = [false, false, false, false, false]
    @State private var paletteCopied: String = ""

    // Music
    @StateObject private var synth = SynthEngine()
    @State private var waveformIndex: Int = 0
    @State private var steps: [Int] = [0, -1, 2, -1, 4, -1, 3, 2]
    @State private var seqPlaying: Bool = false
    @State private var currentStep: Int = -1
    @State private var seqTempo: Double = 112
    @State private var seqTimer: Timer? = nil
    @State private var lastPad: Int = -1

    // Metronome
    @State private var metroTempo: Double = 90
    @State private var metroSignature: Int = 4
    @State private var metroPlaying: Bool = false
    @State private var metroBeat: Int = -1
    @State private var metroFlash: Bool = false
    @State private var metroTimer: Timer? = nil
    @State private var tapTimes: [Date] = []

    // Piano / chords
    @State private var pianoOctave: Int = 4
    @State private var pianoLabels: Bool = true
    @State private var chordMinor: Bool = false
    @State private var lastChord: String = ""

    private let ticker = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()
    private let noteNames = ["До", "Ре", "Ми", "Соль", "Ля", "До", "Ре", "Ми"]
    private let modeNames = ["Орбита", "Фейерверк", "Дождь", "Галактика", "Гравитация"]
    private let paletteNames = ["Тема", "Закат", "Океан", "Неон", "Пастель"]

    private var waveform: LabWaveform {
        LabWaveform(rawValue: waveformIndex) ?? .sine
    }
    private var hapticsOn: Bool { prefs.haptics.wrappedValue }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenTitle(theme: theme, title: "Лаборатория",
                                subtitle: "Частицы, цвет и звук — всё офлайн")
                    particleCard
                    kaleidoscopeCard
                    gradientCard
                    paletteCard
                    synthCard
                    drumCard
                    pianoCard
                    chordCard
                    metronomeCard
                    sequencerCard
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .onReceive(ticker) { _ in stepParticles() }
        .onAppear {
            labVisible = true
            if swatches.isEmpty { regeneratePalette(randomize: false) }
        }
        .onDisappear {
            labVisible = false
            stopSequencer()
            stopMetronome()
        }
        .sheet(item: $shareItem) { item in
            LabActivityView(items: [item.image])
        }
    }

    // MARK: Shared bits

    private func labCaption(_ text: String) -> some View {
        Text(theme.label(text))
            .font(theme.bodyFont(13))
            .tracking(theme.labelTracking)
            .foregroundStyle(theme.muted)
    }

    private func labSliderRow(title: String, icon: String,
                              value: Binding<Double>,
                              range: ClosedRange<Double>,
                              step: Double = 0.01) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(theme.isNothing ? theme.text : theme.primary)
                .frame(width: 26)
            Text(theme.label(title))
                .font(theme.bodyFont(13, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.text)
                .frame(width: 118, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            MorphSlider(theme: theme, value: value, range: range, step: step)
        }
    }

    private func copyText(_ text: String) {
        UIPasteboard.general.string = text
        morphHapticSuccess(enabled: hapticsOn)
    }

    private var audioErrorRow: some View {
        Group {
            if let message = synth.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "speaker.slash.fill")
                        .foregroundStyle(theme.errorColor)
                    Text(message)
                        .font(theme.bodyFont(12))
                        .foregroundStyle(theme.muted)
                }
            }
        }
    }

    // MARK: Palettes

    private func paletteColors(_ index: Int) -> [Color] {
        switch index {
        case 1: // Закат
            return [Color(red: 1.0, green: 0.45, blue: 0.35),
                    Color(red: 1.0, green: 0.62, blue: 0.25),
                    Color(red: 1.0, green: 0.80, blue: 0.35),
                    Color(red: 0.85, green: 0.35, blue: 0.55),
                    Color(red: 0.55, green: 0.35, blue: 0.85)]
        case 2: // Океан
            return [Color(red: 0.15, green: 0.55, blue: 1.0),
                    Color(red: 0.20, green: 0.80, blue: 0.95),
                    Color(red: 0.25, green: 0.95, blue: 0.75),
                    Color(red: 0.35, green: 0.45, blue: 0.95),
                    Color(red: 0.65, green: 0.90, blue: 1.0)]
        case 3: // Неон
            return [Color(red: 0.20, green: 1.0, blue: 0.45),
                    Color(red: 1.0, green: 0.20, blue: 0.85),
                    Color(red: 0.20, green: 0.85, blue: 1.0),
                    Color(red: 1.0, green: 0.95, blue: 0.20),
                    Color(red: 0.65, green: 0.30, blue: 1.0)]
        case 4: // Пастель
            return [Color(red: 1.0, green: 0.75, blue: 0.80),
                    Color(red: 0.75, green: 0.90, blue: 1.0),
                    Color(red: 0.80, green: 1.0, blue: 0.85),
                    Color(red: 1.0, green: 0.90, blue: 0.70),
                    Color(red: 0.88, green: 0.80, blue: 1.0)]
        default: // Тема
            if theme.isNothing {
                return [theme.text, theme.text, theme.muted, theme.red, theme.text]
            }
            return [theme.primary, theme.tertiary, theme.secondary,
                    theme.accent2, theme.primaryContainer]
        }
    }

    private func particleColor(_ particle: LabParticle) -> Color {
        let colors = paletteColors(paletteIndex)
        guard !colors.isEmpty else { return theme.accent }
        return colors[abs(particle.colorIndex) % colors.count]
    }

    // MARK: Particle card

    private var particleCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .flower, icon: "sparkles",
                               fill: theme.primaryContainer,
                               fg: theme.onPrimaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Живой холст", icon: "sparkles")
                    Spacer()
                    Text("\(particles.count)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.muted)
                }
                labCaption("Веди пальцем по холсту. Режим меняет физику частиц.")

                ScrollView(.horizontal, showsIndicators: false) {
                    SegmentedControl(theme: theme, options: modeNames,
                                     selection: $particleMode, haptics: hapticsOn)
                        .padding(.vertical, 2)
                }

                GeometryReader { geo in
                    particleCanvas(frameWidth: geo.size.width, frameHeight: geo.size.height)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let point = CGPoint(
                                        x: min(max(value.location.x / max(geo.size.width, 1), 0), 1),
                                        y: min(max(value.location.y / max(geo.size.height, 1), 0), 1))
                                    touchPoint = point
                                    spawn(at: point, count: 3, spread: 0.16)
                                }
                                .onEnded { _ in touchPoint = nil }
                        )
                }
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                        .stroke(theme.isNothing ? theme.line : Color.clear, lineWidth: 1)
                )

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(0..<paletteNames.count, id: \.self) { index in
                            paletteChip(index)
                        }
                    }
                    .padding(.vertical, 2)
                }

                labSliderRow(title: "Скорость", icon: "gauge.with.dots.needle.50percent",
                             value: $particleSpeed, range: 0.2...2.5)
                labSliderRow(title: "Размер частиц", icon: "circle.dotted",
                             value: $particleSize, range: 0.4...2.2)

                HStack(spacing: 12) {
                    MorphSwitch(theme: theme, isOn: $trailsOn, icon: "scribble.variable")
                    Text(theme.label("Шлейфы"))
                        .font(theme.bodyFont(13, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    Spacer()
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        MorphChip(theme: theme, title: "Вспышка", icon: "burst.fill",
                                  selected: false, haptics: hapticsOn) {
                            morphHaptic(enabled: hapticsOn, style: .heavy)
                            spawn(at: CGPoint(x: 0.5, y: 0.5), count: 80, spread: 0.6)
                        }
                        MorphChip(theme: theme, title: "Фонтан", icon: "arrow.up.circle.fill",
                                  selected: false, haptics: hapticsOn) {
                            spawnFountain()
                        }
                        MorphChip(theme: theme, title: "Очистить", icon: "trash",
                                  selected: false, haptics: hapticsOn) {
                            particles.removeAll()
                        }
                        MorphChip(theme: theme, title: "Поделиться", icon: "square.and.arrow.up",
                                  selected: false, haptics: hapticsOn) {
                            shareParticleSnapshot()
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func paletteChip(_ index: Int) -> some View {
        let selected = paletteIndex == index
        return Button {
            morphHapticSelection(enabled: hapticsOn)
            paletteIndex = index
        } label: {
            HStack(spacing: 6) {
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { dotIndex in
                        Circle()
                            .fill(paletteColors(index)[dotIndex])
                            .frame(width: 9, height: 9)
                    }
                }
                Text(theme.label(paletteNames[index]))
                    .font(theme.bodyFont(13, weight: .bold))
                    .tracking(theme.labelTracking)
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? theme.onPrimaryContainer : theme.text)
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(
                RoundedRectangle(cornerRadius: theme.chipRadius, style: .continuous)
                    .fill(selected ? theme.primaryContainer : theme.surfaceContainerHigh)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.chipRadius, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: selected ? 0 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func particleCanvas(frameWidth: CGFloat, frameHeight: CGFloat) -> some View {
        Canvas { ctx, canvasSize in
            let bgRect = CGRect(origin: .zero, size: canvasSize)
            ctx.fill(Path(bgRect),
                     with: .color(theme.isNothing ? theme.bg : theme.surfaceContainerLow))
            if theme.isNothing {
                let gridStep: CGFloat = 26
                var gx: CGFloat = gridStep
                while gx < canvasSize.width {
                    var gy: CGFloat = gridStep
                    while gy < canvasSize.height {
                        let dotRect = CGRect(x: gx - 1.5, y: gy - 1.5, width: 3, height: 3)
                        ctx.fill(Path(ellipseIn: dotRect), with: .color(theme.faint))
                        gy += gridStep
                    }
                    gx += gridStep
                }
            }
            for particle in particles {
                let color = particleColor(particle)
                if trailsOn {
                    for (trailIndex, point) in particle.trail.enumerated() {
                        let fade = Double(trailIndex + 1) / Double(max(particle.trail.count, 1))
                        let diameter = CGFloat(2.0 + 5.0 * particleSize * fade) * CGFloat(particle.life)
                        let rect = CGRect(x: point.x * canvasSize.width - diameter / 2,
                                          y: point.y * canvasSize.height - diameter / 2,
                                          width: diameter, height: diameter)
                        ctx.fill(Path(ellipseIn: rect),
                                 with: .color(color.opacity(0.10 + 0.35 * fade * particle.life)))
                    }
                }
                let diameter = CGFloat(7.0 * particleSize) * CGFloat(max(particle.life, 0.15))
                let rect = CGRect(x: particle.pos.x * canvasSize.width - diameter / 2,
                                  y: particle.pos.y * canvasSize.height - diameter / 2,
                                  width: diameter, height: diameter)
                ctx.fill(Path(ellipseIn: rect), with: .color(color.opacity(particle.life)))
            }
        }
        .frame(width: frameWidth, height: frameHeight)
    }

    private func spawn(at point: CGPoint, count: Int, spread: Double) {
        let colorCount = max(paletteColors(paletteIndex).count, 1)
        for _ in 0..<count {
            let angle = Double.random(in: 0..<(2 * Double.pi))
            let magnitude = Double.random(in: 0.03...max(spread, 0.04))
            var velocity = CGPoint(x: CGFloat(cos(angle) * magnitude),
                                   y: CGFloat(sin(angle) * magnitude))
            if particleMode == 2 { // Дождь падает вниз
                velocity = CGPoint(x: CGFloat(Double.random(in: -0.02...0.02)),
                                   y: CGFloat(Double.random(in: 0.25...0.45)))
            }
            particles.append(LabParticle(pos: point, vel: velocity,
                                         colorIndex: Int.random(in: 0..<colorCount),
                                         life: 1.0))
        }
        if particles.count > 260 {
            particles.removeFirst(particles.count - 260)
        }
    }

    private func spawnFountain() {
        for _ in 0..<60 {
            let angle = -Double.pi / 2 + Double.random(in: -0.45...0.45)
            let magnitude = Double.random(in: 0.45...0.85)
            particles.append(LabParticle(
                pos: CGPoint(x: 0.5, y: 0.97),
                vel: CGPoint(x: CGFloat(cos(angle) * magnitude),
                             y: CGFloat(sin(angle) * magnitude)),
                colorIndex: Int.random(in: 0..<5), life: 1.0))
        }
        if particles.count > 260 {
            particles.removeFirst(particles.count - 260)
        }
    }

    private func stepParticles() {
        guard labVisible else { return }
        tickCount += 1
        emitterAngle += 0.035 * particleSpeed

        // Ambient emitters per mode
        switch particleMode {
        case 1: // Фейерверк: периодические залпы
            if tickCount % 55 == 0 {
                spawn(at: CGPoint(x: Double.random(in: 0.2...0.8),
                                  y: Double.random(in: 0.2...0.45)),
                      count: 46, spread: 0.5)
            }
        case 2: // Дождь: капли сверху
            if particles.count < 170 {
                spawn(at: CGPoint(x: Double.random(in: 0.02...0.98), y: 0.01),
                      count: 2, spread: 0.05)
            }
        case 4: // Гравитация: редкие капли сверху
            if particles.count < 110 && tickCount % 3 == 0 {
                spawn(at: CGPoint(x: Double.random(in: 0.1...0.9), y: 0.03),
                      count: 1, spread: 0.06)
            }
        default: // Орбита и Галактика: вращающийся эмиттер
            if particles.count < 95 {
                let radius: Double = particleMode == 3 ? 0.38 : 0.30
                let center = CGPoint(x: 0.5 + radius * cos(emitterAngle),
                                     y: 0.5 + radius * sin(emitterAngle * 1.3))
                spawn(at: center, count: 1, spread: 0.10)
            }
        }

        let dt = 1.0 / 30.0 * particleSpeed
        var next: [LabParticle] = []
        next.reserveCapacity(particles.count)
        for var particle in particles {
            particle.trail.append(particle.pos)
            if particle.trail.count > 9 { particle.trail.removeFirst() }
            let dx = 0.5 - particle.pos.x
            let dy = 0.5 - particle.pos.y
            switch particleMode {
            case 1: // Фейерверк: гравитация вниз, сопротивление
                particle.vel.y += CGFloat(0.55 * dt)
                particle.vel.x *= 0.985
                particle.vel.y *= 0.992
            case 2: // Дождь: ускорение вниз
                particle.vel.y += CGFloat(0.35 * dt)
                particle.vel.x *= 0.99
            case 3: // Галактика: сильная закрутка к центру
                particle.vel.x += (dx * 0.22 - dy * 0.55) * CGFloat(dt)
                particle.vel.y += (dy * 0.22 + dx * 0.55) * CGFloat(dt)
                particle.vel.x *= 0.994
                particle.vel.y *= 0.994
            case 4: // Гравитация: падение + притяжение к пальцу
                particle.vel.y += CGFloat(0.85 * dt)
                if let target = touchPoint {
                    particle.vel.x += (target.x - particle.pos.x) * CGFloat(2.2 * dt)
                    particle.vel.y += (target.y - particle.pos.y) * CGFloat(2.2 * dt)
                }
                particle.vel.x *= 0.99
                particle.vel.y *= 0.995
            default: // Орбита
                particle.vel.x += (dx * 0.10 - dy * 0.16) * CGFloat(dt)
                particle.vel.y += (dy * 0.10 + dx * 0.16) * CGFloat(dt)
                particle.vel.x *= 0.985
                particle.vel.y *= 0.985
            }
            particle.pos.x += particle.vel.x * CGFloat(dt)
            particle.pos.y += particle.vel.y * CGFloat(dt)
            if particleMode == 2 {
                // Дождь умирает у земли
                if particle.pos.y > 0.99 { particle.life = 0 }
                if particle.pos.x < 0 { particle.pos.x = 1 }
                if particle.pos.x > 1 { particle.pos.x = 0 }
            } else if particleMode == 4 {
                if particle.pos.y > 0.985 {
                    particle.pos.y = 0.985
                    particle.vel.y = -abs(particle.vel.y) * 0.55
                    particle.vel.x *= 0.85
                }
                if particle.pos.x < 0.01 { particle.pos.x = 0.01; particle.vel.x = abs(particle.vel.x) * 0.7 }
                if particle.pos.x > 0.99 { particle.pos.x = 0.99; particle.vel.x = -abs(particle.vel.x) * 0.7 }
                if particle.pos.y < 0.01 { particle.pos.y = 0.01; particle.vel.y = abs(particle.vel.y) * 0.7 }
            } else {
                if particle.pos.x < 0.01 { particle.pos.x = 0.01; particle.vel.x = abs(particle.vel.x) }
                if particle.pos.x > 0.99 { particle.pos.x = 0.99; particle.vel.x = -abs(particle.vel.x) }
                if particle.pos.y < 0.01 { particle.pos.y = 0.01; particle.vel.y = abs(particle.vel.y) }
                if particle.pos.y > 0.99 { particle.pos.y = 0.99; particle.vel.y = -abs(particle.vel.y) }
            }
            let decay: Double = particleMode == 2 ? 0.05 : 0.10
            particle.life -= dt * decay
            if particle.life > 0.02 { next.append(particle) }
        }
        particles = next
    }

    @MainActor
    private func shareParticleSnapshot() {
        let snapshot = particleCanvas(frameWidth: 360, frameHeight: 360)
        let renderer = ImageRenderer(content: snapshot)
        renderer.scale = 3
        if let image = renderer.uiImage {
            shareItem = LabShareItem(image: image)
        }
    }

    // MARK: Kaleidoscope

    private var kaleidoscopeCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .clover, icon: "scribble.variable",
                               fill: theme.tertiaryContainer,
                               fg: theme.onTertiaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Калейдоскоп", icon: "scribble.variable")
                }
                labCaption("Рисуй пальцем — рисунок повторится симметрично.")

                GeometryReader { geo in
                    kaleidoscopeCanvas(frameWidth: geo.size.width, frameHeight: geo.size.height)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let point = CGPoint(
                                        x: min(max(value.location.x / max(geo.size.width, 1), 0), 1),
                                        y: min(max(value.location.y / max(geo.size.height, 1), 0), 1))
                                    if currentStroke == nil {
                                        currentStroke = LabStroke(points: [point],
                                                                  colorIndex: brushColorIndex,
                                                                  width: brushWidth)
                                    } else {
                                        currentStroke?.points.append(point)
                                    }
                                }
                                .onEnded { _ in
                                    if let finished = currentStroke, !finished.points.isEmpty {
                                        strokes.append(finished)
                                        if strokes.count > 120 {
                                            strokes.removeFirst(strokes.count - 120)
                                        }
                                    }
                                    currentStroke = nil
                                }
                        )
                }
                .frame(height: 280)
                .clipShape(RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                        .stroke(theme.isNothing ? theme.line : Color.clear, lineWidth: 1)
                )

                HStack(spacing: 10) {
                    Text(theme.label("Симметрия"))
                        .font(theme.bodyFont(13, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    SegmentedControl(theme: theme, options: ["4", "6", "8"],
                                     selection: Binding(
                                        get: { symmetry == 4 ? 0 : (symmetry == 8 ? 2 : 1) },
                                        set: { symmetry = [4, 6, 8][min(max($0, 0), 2)] }),
                                     haptics: hapticsOn)
                    Spacer()
                }

                HStack(spacing: 8) {
                    ForEach(0..<5, id: \.self) { index in
                        Button {
                            morphHapticSelection(enabled: hapticsOn)
                            brushColorIndex = index
                        } label: {
                            ZStack {
                                Circle().fill(paletteColors(paletteIndex)[index])
                                    .frame(width: brushColorIndex == index ? 38 : 30,
                                           height: brushColorIndex == index ? 38 : 30)
                                if brushColorIndex == index {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 13, weight: .heavy))
                                        .foregroundStyle(Color.white)
                                }
                            }
                            .frame(width: 42, height: 42)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Цвет кисти \(index + 1)")
                    }
                    Spacer()
                }

                labSliderRow(title: "Толщина кисти", icon: "paintbrush.pointed.fill",
                             value: $brushWidth, range: 2...14, step: 0.5)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        MorphChip(theme: theme, title: "Отменить", icon: "arrow.uturn.backward",
                                  selected: false, haptics: hapticsOn) {
                            if !strokes.isEmpty { strokes.removeLast() }
                        }
                        MorphChip(theme: theme, title: "Очистить", icon: "trash",
                                  selected: false, haptics: hapticsOn) {
                            strokes.removeAll()
                            currentStroke = nil
                        }
                        MorphChip(theme: theme, title: "Случайный узор", icon: "dice.fill",
                                  selected: false, haptics: hapticsOn) {
                            randomKaleidoscope()
                        }
                        MorphChip(theme: theme, title: "Поделиться", icon: "square.and.arrow.up",
                                  selected: false, haptics: hapticsOn) {
                            shareKaleidoscopeSnapshot()
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func kaleidoscopeCanvas(frameWidth: CGFloat, frameHeight: CGFloat) -> some View {
        Canvas { ctx, canvasSize in
            let bgRect = CGRect(origin: .zero, size: canvasSize)
            ctx.fill(Path(bgRect),
                     with: .color(theme.isNothing ? theme.bg : theme.surfaceContainerLow))
            var allStrokes = strokes
            if let active = currentStroke { allStrokes.append(active) }
            let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            let colors = paletteColors(paletteIndex)
            for stroke in allStrokes {
                let color = colors[abs(stroke.colorIndex) % max(colors.count, 1)]
                for segment in 0..<symmetry {
                    let baseAngle = Double(segment) / Double(max(symmetry, 1)) * 2 * Double.pi
                    for mirrored in [false, true] {
                        var path = Path()
                        var started = false
                        for point in stroke.points {
                            var px = Double(point.x * canvasSize.width - center.x)
                            let py = Double(point.y * canvasSize.height - center.y)
                            if mirrored { px = -px }
                            let rx = px * cos(baseAngle) - py * sin(baseAngle)
                            let ry = px * sin(baseAngle) + py * cos(baseAngle)
                            let drawn = CGPoint(x: center.x + CGFloat(rx),
                                                y: center.y + CGFloat(ry))
                            if started {
                                path.addLine(to: drawn)
                            } else {
                                path.move(to: drawn)
                                // dot so single taps are visible
                                let dotRect = CGRect(x: drawn.x - CGFloat(stroke.width) / 2,
                                                     y: drawn.y - CGFloat(stroke.width) / 2,
                                                     width: CGFloat(stroke.width),
                                                     height: CGFloat(stroke.width))
                                ctx.fill(Path(ellipseIn: dotRect), with: .color(color))
                                started = true
                            }
                        }
                        ctx.stroke(path, with: .color(color),
                                   style: StrokeStyle(lineWidth: CGFloat(stroke.width),
                                                      lineCap: .round, lineJoin: .round))
                    }
                }
            }
        }
        .frame(width: frameWidth, height: frameHeight)
    }

    private func randomKaleidoscope() {
        morphHaptic(enabled: hapticsOn)
        for strokeIndex in 0..<4 {
            var points: [CGPoint] = []
            var px = Double.random(in: 0.55...0.85)
            var py = Double.random(in: 0.15...0.45)
            for _ in 0..<26 {
                points.append(CGPoint(x: px, y: py))
                px += Double.random(in: -0.035...0.035)
                py += Double.random(in: -0.035...0.035)
                px = min(max(px, 0.52), 0.95)
                py = min(max(py, 0.05), 0.48)
            }
            strokes.append(LabStroke(points: points,
                                     colorIndex: strokeIndex % 5,
                                     width: Double.random(in: 3...8)))
        }
    }

    @MainActor
    private func shareKaleidoscopeSnapshot() {
        let snapshot = kaleidoscopeCanvas(frameWidth: 360, frameHeight: 360)
        let renderer = ImageRenderer(content: snapshot)
        renderer.scale = 3
        if let image = renderer.uiImage {
            shareItem = LabShareItem(image: image)
        }
    }

    // MARK: Gradient generator

    private var gradientCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .arch, icon: "paintpalette.fill",
                               fill: theme.secondaryContainer,
                               fg: theme.onSecondaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Генератор градиентов", icon: "paintpalette.fill")
                }

                RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                    .fill(LinearGradient(
                        colors: [gradColorA, gradColorB],
                        startPoint: gradientStart, endPoint: gradientEnd))
                    .frame(height: 130)
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                            .stroke(theme.isNothing ? theme.line : Color.clear, lineWidth: 1)
                    )

                HStack(spacing: 12) {
                    colorWell(title: "Цвет A", color: $gradColorA)
                    Button {
                        morphHapticSelection(enabled: hapticsOn)
                        let swap = gradColorA
                        gradColorA = gradColorB
                        gradColorB = swap
                    } label: {
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(theme.onPrimaryContainer)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(theme.primaryContainer))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Поменять цвета местами")
                    colorWell(title: "Цвет B", color: $gradColorB)
                }

                labSliderRow(title: "Угол \(Int(gradAngle))°", icon: "angle",
                             value: $gradAngle, range: 0...360, step: 1)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        MorphChip(theme: theme, title: "Случайный", icon: "dice.fill",
                                  selected: false, haptics: hapticsOn) {
                            gradColorA = labRandomColor()
                            gradColorB = labRandomColor()
                            gradAngle = Double(Int.random(in: 0...360))
                        }
                        MorphChip(theme: theme, title: "Копировать HEX", icon: "doc.on.doc",
                                  selected: false, haptics: hapticsOn) {
                            let text = "\(labHex(gradColorA)) → \(labHex(gradColorB))"
                            copyText(text)
                            gradCopied = text
                        }
                        MorphChip(theme: theme, title: "Копировать CSS", icon: "curlybraces",
                                  selected: false, haptics: hapticsOn) {
                            let text = "linear-gradient(\(Int(gradAngle))deg, \(labHex(gradColorA)), \(labHex(gradColorB)))"
                            copyText(text)
                            gradCopied = "CSS скопирован"
                        }
                    }
                    .padding(.vertical, 2)
                }
                if !gradCopied.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(theme.primary)
                        Text(gradCopied)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                }
            }
        }
    }

    private var gradientStart: UnitPoint {
        let radians = gradAngle * Double.pi / 180
        return UnitPoint(x: 0.5 - 0.5 * cos(radians), y: 0.5 - 0.5 * sin(radians))
    }
    private var gradientEnd: UnitPoint {
        let radians = gradAngle * Double.pi / 180
        return UnitPoint(x: 0.5 + 0.5 * cos(radians), y: 0.5 + 0.5 * sin(radians))
    }

    private func colorWell(title: String, color: Binding<Color>) -> some View {
        VStack(spacing: 6) {
            ColorPicker(title, selection: color, supportsOpacity: false)
                .labelsHidden()
                .scaleEffect(1.25)
                .frame(height: 40)
            Text(theme.label(title))
                .font(theme.bodyFont(11, weight: .bold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
            Text(labHex(color.wrappedValue))
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundStyle(theme.text)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22, style: .continuous)
                .fill(theme.surfaceContainerHigh)
        )
    }

    // MARK: Palette generator

    private var paletteCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .cookie, icon: "swatchpalette.fill",
                               fill: theme.primaryContainer,
                               fg: theme.onPrimaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Генератор палитр", icon: "swatchpalette.fill")
                }
                labCaption("Пять гармоничных цветов от базового. Нажми на цвет, чтобы скопировать HEX, замок защищает от перегенерации.")

                HStack(spacing: 12) {
                    colorWell(title: "Базовый цвет", color: $seedColor)
                        .onChange(of: seedColor) { _, _ in
                            regeneratePalette(randomize: false)
                        }
                }

                HStack(spacing: 8) {
                    ForEach(0..<5, id: \.self) { index in
                        swatchView(index)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        MorphChip(theme: theme, title: "Новая палитра", icon: "arrow.triangle.2.circlepath",
                                  selected: false, haptics: hapticsOn) {
                            regeneratePalette(randomize: true)
                        }
                        MorphChip(theme: theme, title: "Случайный базовый", icon: "dice.fill",
                                  selected: false, haptics: hapticsOn) {
                            seedColor = labRandomColor()
                            regeneratePalette(randomize: true)
                        }
                        MorphChip(theme: theme, title: "Копировать все", icon: "doc.on.doc",
                                  selected: false, haptics: hapticsOn) {
                            let text = swatches.map { labHex($0) }.joined(separator: ", ")
                            copyText(text)
                            paletteCopied = text
                        }
                    }
                    .padding(.vertical, 2)
                }
                if !paletteCopied.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(theme.primary)
                        Text(paletteCopied)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(theme.muted)
                            .lineLimit(2)
                    }
                }
            }
        }
    }

    private func swatchView(_ index: Int) -> some View {
        let swatchColor = index < swatches.count ? swatches[index] : theme.surface2
        let locked = index < lockedSwatches.count ? lockedSwatches[index] : false
        return VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 20, style: .continuous)
                    .fill(swatchColor)
                    .frame(height: 84)
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 20, style: .continuous)
                            .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                    )
                    .onTapGesture {
                        copyText(labHex(swatchColor))
                        paletteCopied = labHex(swatchColor)
                    }
                Button {
                    morphHapticSelection(enabled: hapticsOn)
                    if index < lockedSwatches.count {
                        lockedSwatches[index].toggle()
                    }
                } label: {
                    Image(systemName: locked ? "lock.fill" : "lock.open")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 26, height: 26)
                        .background(Circle().fill(Color.black.opacity(0.35)))
                }
                .buttonStyle(.plain)
                .padding(5)
                .accessibilityLabel(locked ? "Разблокировать цвет \(index + 1)" : "Заблокировать цвет \(index + 1)")
            }
            Text(labHex(swatchColor))
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func regeneratePalette(randomize: Bool) {
        let seed = labHSB(seedColor)
        let offsets: [Double] = randomize
            ? [0,
               Double.random(in: 18...55),
               Double.random(in: 150...210),
               Double.random(in: 195...250),
               Double.random(in: -60...(-18))]
            : [0, 32, 180, 212, -32]
        let brightnesses: [Double] = [seed.brightness,
                                      min(seed.brightness + 0.12, 1),
                                      seed.brightness,
                                      max(seed.brightness - 0.18, 0.25),
                                      min(seed.brightness + 0.22, 1)]
        let saturations: [Double] = [seed.saturation,
                                     max(seed.saturation - 0.15, 0.2),
                                     seed.saturation,
                                     min(seed.saturation + 0.1, 1),
                                     max(seed.saturation - 0.3, 0.15)]
        var result: [Color] = []
        for index in 0..<5 {
            if index < swatches.count, index < lockedSwatches.count, lockedSwatches[index] {
                result.append(swatches[index])
            } else {
                var hue = seed.hue + offsets[index] / 360.0
                hue = hue - floor(hue)
                result.append(Color(hue: hue,
                                    saturation: saturations[index],
                                    brightness: brightnesses[index]))
            }
        }
        swatches = result
    }

    // MARK: Synth pads

    private var synthCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .blob, icon: "pianokeys",
                               fill: theme.tertiaryContainer,
                               fg: theme.onTertiaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Синтезатор", icon: "pianokeys")
                }
                labCaption("Восемь нот пентатоники — фальшивить не получится. Форма волны меняет тембр.")

                ScrollView(.horizontal, showsIndicators: false) {
                    SegmentedControl(theme: theme,
                                     options: LabWaveform.allCases.map { $0.title },
                                     selection: $waveformIndex, haptics: hapticsOn)
                        .padding(.vertical, 2)
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                    GridItem(.flexible()), GridItem(.flexible())],
                          spacing: 10) {
                    ForEach(0..<8, id: \.self) { index in
                        padButton(index)
                    }
                }
                audioErrorRow
            }
        }
    }

    private func padButton(_ index: Int) -> some View {
        let kinds: [ExpressiveShapeKind] = [.blob, .cookie, .flower, .clover,
                                            .bun, .squircle, .diamond, .arch]
        return Button {
            morphHaptic(enabled: hapticsOn, style: .light)
            lastPad = index
            synth.play(note: index, waveform: waveform)
            spawn(at: CGPoint(x: 0.15 + 0.10 * Double(index), y: 0.85),
                  count: 8, spread: 0.25)
        } label: {
            ZStack {
                if theme.isMaterial {
                    ExpressiveShape(kind: kinds[index % kinds.count])
                        .fill(padColor(index))
                } else {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(theme.isNothing ? theme.line : Color.clear, lineWidth: 1)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(lastPad == index ? theme.surface2 : theme.surface)
                        )
                }
                VStack(spacing: 4) {
                    if theme.isNothing {
                        Circle().fill(index == 0 ? theme.red : theme.faint)
                            .frame(width: 8, height: 8)
                    }
                    Text(noteNames[index])
                        .font(theme.bodyFont(16, weight: .heavy))
                        .foregroundStyle(theme.isNothing ? theme.text : theme.onAccent)
                    Text("\(index + 1)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(theme.isNothing ? theme.muted : theme.onAccent.opacity(0.7))
                }
            }
            .frame(height: 76)
            .scaleEffect(lastPad == index ? 1.04 : 1.0)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Нота \(noteNames[index])")
    }

    private func padColor(_ index: Int) -> Color {
        let colors = paletteColors(paletteIndex == 0 ? 3 : paletteIndex)
        return colors[index % max(colors.count, 1)]
    }

    // MARK: Drum pads

    private var drumCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .bun, icon: "metronome.fill",
                               fill: theme.secondaryContainer,
                               fg: theme.onSecondaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Барабаны", icon: "circle.circle")
                }
                labCaption("Все звуки синтезируются на месте, без сэмплов.")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                          spacing: 10) {
                    ForEach(LabDrum.allCases, id: \.rawValue) { drum in
                        drumButton(drum)
                    }
                }
                MorphChip(theme: theme, title: "Демо-бит", icon: "play.fill",
                          selected: false, haptics: hapticsOn) {
                    playDemoBeat()
                }
                audioErrorRow
            }
        }
    }

    private func drumButton(_ drum: LabDrum) -> some View {
        Button {
            morphHaptic(enabled: hapticsOn, style: .medium)
            synth.playDrum(drum)
            spawn(at: CGPoint(x: 0.25 + 0.18 * Double(drum.rawValue), y: 0.8),
                  count: 10, spread: 0.3)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: drum.icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(theme.isNothing ? theme.text : theme.onPrimaryContainer)
                Text(theme.label(drum.title))
                    .font(theme.bodyFont(16, weight: .heavy))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                Spacer()
            }
            .padding(.horizontal, 16)
            .frame(height: 64)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26, style: .continuous)
                    .fill(theme.isNothing ? theme.surface2 : theme.primaryContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26, style: .continuous)
                    .stroke(theme.isNothing ? theme.line : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Барабан: \(drum.title)")
    }

    private func playDemoBeat() {
        // 8 шагов: бочка, хэт, снейр, хэт...
        let pattern: [LabDrum] = [.kick, .hat, .snare, .hat, .kick, .hat, .snare, .clap]
        for (index, drum) in pattern.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.24) {
                synth.playDrum(drum)
            }
        }
    }

    // MARK: Piano

    private var pianoCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .pill, icon: "pianokeys.inverse",
                               fill: theme.primaryContainer,
                               fg: theme.onPrimaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Пианино", icon: "pianokeys")
                    Spacer()
                    HStack(spacing: 8) {
                        CircleIconButton(theme: theme, icon: "minus", haptics: hapticsOn) {
                            pianoOctave = max(2, pianoOctave - 1)
                        }
                        Text("\(pianoOctave)")
                            .font(.system(size: 16, weight: .heavy, design: .monospaced))
                            .foregroundStyle(theme.text)
                            .frame(width: 22)
                        CircleIconButton(theme: theme, icon: "plus", haptics: hapticsOn) {
                            pianoOctave = min(6, pianoOctave + 1)
                        }
                    }
                }
                labCaption("Одна октава от До до До. Стрелки меняют октаву, тембр берётся из синтезатора выше.")

                pianoKeyboard

                HStack(spacing: 12) {
                    MorphSwitch(theme: theme, isOn: $pianoLabels, icon: "textformat")
                    Text(theme.label("Подписи нот"))
                        .font(theme.bodyFont(13, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    Spacer()
                }
                audioErrorRow
            }
        }
    }

    private var pianoKeyboard: some View {
        // Белые клавиши: До Ре Ми Фа Соль Ля Си До (полутоны от До)
        let whiteSemitones = [0, 2, 4, 5, 7, 9, 11, 12]
        let whiteNames = ["До", "Ре", "Ми", "Фа", "Соль", "Ля", "Си", "До"]
        // Чёрные: после какой белой клавиши стоит, полутон, имя
        let blackKeys: [(after: Int, semitone: Int, name: String)] = [
            (0, 1, "До#"), (1, 3, "Ре#"), (3, 6, "Фа#"), (4, 8, "Соль#"), (5, 10, "Ля#"),
        ]
        return GeometryReader { geo in
            let whiteWidth = geo.size.width / 8
            ZStack(alignment: .topLeading) {
                HStack(spacing: 2) {
                    ForEach(0..<8, id: \.self) { index in
                        Button {
                            morphHaptic(enabled: hapticsOn, style: .light)
                            synth.playFrequency(labMidiFrequency(
                                midi: 12 * (pianoOctave + 1) + whiteSemitones[index]),
                                                waveform: waveform)
                        } label: {
                            VStack {
                                Spacer()
                                if pianoLabels {
                                    Text(whiteNames[index])
                                        .font(theme.bodyFont(11, weight: .bold))
                                        .foregroundStyle(Color.black.opacity(0.65))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                        .padding(.bottom, 8)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 150)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(theme.isNothing && theme.dark
                                          ? Color(red: 0.92, green: 0.92, blue: 0.90)
                                          : Color.white)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Клавиша \(whiteNames[index])")
                    }
                }
                ForEach(0..<blackKeys.count, id: \.self) { index in
                    let black = blackKeys[index]
                    Button {
                        morphHaptic(enabled: hapticsOn, style: .light)
                        synth.playFrequency(labMidiFrequency(
                            midi: 12 * (pianoOctave + 1) + black.semitone),
                                            waveform: waveform)
                    } label: {
                        VStack {
                            Spacer()
                            if pianoLabels {
                                Text(black.name)
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(Color.white.opacity(0.8))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.5)
                                    .padding(.bottom, 6)
                            }
                        }
                        .frame(width: whiteWidth * 0.62, height: 95)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(theme.isNothing ? Color.black : Color(red: 0.10, green: 0.10, blue: 0.14))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                        )
                    }
                    .buttonStyle(.plain)
                    .offset(x: whiteWidth * CGFloat(black.after + 1) - whiteWidth * 0.31 - 1, y: 0)
                    .accessibilityLabel("Клавиша \(black.name)")
                }
            }
        }
        .frame(height: 150)
    }

    // MARK: Chords

    private var chordCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .diamond, icon: "music.note.list",
                               fill: theme.tertiaryContainer,
                               fg: theme.onTertiaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Аккорды", icon: "music.note.list")
                }
                labCaption("Трезвучия одной кнопкой. Прогрессия До — Соль — Ля минор — Фа звучит всегда хорошо.")

                SegmentedControl(theme: theme, options: ["Мажор", "Минор"],
                                 selection: Binding(get: { chordMinor ? 1 : 0 },
                                                    set: { chordMinor = $0 == 1 }),
                                 haptics: hapticsOn)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                    GridItem(.flexible())],
                          spacing: 10) {
                    ForEach(0..<6, id: \.self) { index in
                        chordButton(index)
                    }
                }
                if !lastChord.isEmpty {
                    Text(theme.label("Сейчас звучит: \(lastChord)"))
                        .font(theme.bodyFont(13, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.muted)
                }
                audioErrorRow
            }
        }
    }

    private func chordButton(_ index: Int) -> some View {
        let rootNames = ["До", "Ре", "Ми", "Фа", "Соль", "Ля"]
        let rootSemitones = [0, 2, 4, 5, 7, 9]
        let title = rootNames[index] + (chordMinor ? "m" : "")
        return Button {
            morphHaptic(enabled: hapticsOn, style: .medium)
            let baseMidi = 12 * (pianoOctave + 1) + rootSemitones[index]
            let intervals = chordMinor ? [0, 3, 7, 12] : [0, 4, 7, 12]
            synth.playChord(frequencies: intervals.map { labMidiFrequency(midi: baseMidi + $0) },
                            waveform: waveform)
            lastChord = title
            spawn(at: CGPoint(x: 0.2 + 0.12 * Double(index), y: 0.75),
                  count: 14, spread: 0.35)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: "music.note")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(theme.isNothing ? theme.red : theme.onTertiaryContainer)
                Text(title)
                    .font(theme.bodyFont(17, weight: .heavy))
                    .foregroundStyle(theme.text)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 70)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24, style: .continuous)
                    .fill(theme.isNothing ? theme.surface2 : theme.tertiaryContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24, style: .continuous)
                    .stroke(theme.isNothing ? theme.line : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Аккорд \(title)")
    }

    // MARK: Metronome

    private var metronomeCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .semicircle, icon: "metronome.fill",
                               fill: theme.primaryContainer,
                               fg: theme.onPrimaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Метроном", icon: "metronome.fill")
                    Spacer()
                    Text("\(Int(metroTempo)) BPM")
                        .font(.system(size: 15, weight: .heavy, design: .monospaced))
                        .foregroundStyle(theme.text)
                }

                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(metroFlash
                                  ? (theme.isNothing ? theme.red : theme.primary)
                                  : theme.surfaceContainerHigh)
                            .frame(width: 64, height: 64)
                        Image(systemName: "metronome.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(metroFlash ? theme.onPrimary : theme.muted)
                    }
                    HStack(spacing: 8) {
                        ForEach(0..<metroSignature, id: \.self) { beat in
                            Circle()
                                .fill(metroPlaying && metroBeat == beat
                                      ? (beat == 0 ? theme.red : (theme.isNothing ? theme.text : theme.primary))
                                      : theme.faint)
                                .frame(width: beat == 0 ? 18 : 14,
                                       height: beat == 0 ? 18 : 14)
                        }
                    }
                    Spacer()
                }

                labSliderRow(title: "Темп", icon: "metronome",
                             value: $metroTempo, range: 40...208, step: 1)
                    .onChange(of: metroTempo) { _, _ in
                        if metroPlaying { restartMetronomeTimer() }
                    }

                HStack(spacing: 10) {
                    Text(theme.label("Размер"))
                        .font(theme.bodyFont(13, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    SegmentedControl(theme: theme, options: ["2/4", "3/4", "4/4"],
                                     selection: Binding(
                                        get: { metroSignature - 2 },
                                        set: { metroSignature = min(max($0, 0), 2) + 2 }),
                                     haptics: hapticsOn)
                    Spacer()
                }

                HStack(spacing: 10) {
                    PrimaryButton(theme: theme,
                                  title: metroPlaying ? "Стоп" : "Старт",
                                  icon: metroPlaying ? "stop.fill" : "play.fill",
                                  haptics: hapticsOn) {
                        if metroPlaying { stopMetronome() } else { startMetronome() }
                    }
                    MorphChip(theme: theme, title: "Tap tempo", icon: "hand.tap.fill",
                              selected: false, haptics: hapticsOn) {
                        tapTempo()
                    }
                }
                audioErrorRow
            }
        }
    }

    private func startMetronome() {
        metroPlaying = true
        metroBeat = -1
        restartMetronomeTimer()
        advanceMetronomeBeat()
    }

    private func stopMetronome() {
        metroPlaying = false
        metroBeat = -1
        metroFlash = false
        metroTimer?.invalidate()
        metroTimer = nil
    }

    private func restartMetronomeTimer() {
        metroTimer?.invalidate()
        let interval = 60.0 / max(metroTempo, 1)
        metroTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            DispatchQueue.main.async { advanceMetronomeBeat() }
        }
    }

    private func advanceMetronomeBeat() {
        guard metroPlaying else { return }
        metroBeat = (metroBeat + 1) % max(metroSignature, 1)
        synth.playClick(accent: metroBeat == 0)
        morphHaptic(enabled: hapticsOn, style: metroBeat == 0 ? .medium : .light)
        metroFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            metroFlash = false
        }
    }

    private func tapTempo() {
        let now = Date()
        tapTimes = tapTimes.filter { now.timeIntervalSince($0) < 2.5 }
        tapTimes.append(now)
        if tapTimes.count >= 2 {
            var intervals: [Double] = []
            for index in 1..<tapTimes.count {
                intervals.append(tapTimes[index].timeIntervalSince(tapTimes[index - 1]))
            }
            let average = intervals.reduce(0, +) / Double(max(intervals.count, 1))
            if average > 0.2 {
                metroTempo = min(max((60.0 / average).rounded(), 40), 208)
                if metroPlaying { restartMetronomeTimer() }
            }
        }
        morphHaptic(enabled: hapticsOn, style: .light)
    }

    // MARK: Sequencer

    private var sequencerCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: .squircle, icon: "waveform",
                               fill: theme.secondaryContainer,
                               fg: theme.onSecondaryContainer, size: 40)
                    SectionTitle(theme: theme, title: "Секвенсор", icon: "waveform")
                }
                labCaption("Нажимай на шаги: нота меняется по кругу, после последней — пауза.")

                HStack(spacing: 8) {
                    ForEach(0..<8, id: \.self) { index in
                        stepButton(index)
                    }
                }

                labSliderRow(title: "Темп \(Int(seqTempo))", icon: "metronome.fill",
                             value: $seqTempo, range: 60...180, step: 1)
                    .onChange(of: seqTempo) { _, _ in
                        if seqPlaying { restartSequencerTimer() }
                    }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        MorphChip(theme: theme, title: "Случайная петля", icon: "dice.fill",
                                  selected: false, haptics: hapticsOn) {
                            steps = (0..<8).map { _ in
                                Bool.random() && Bool.random() ? -1 : Int.random(in: 0...7)
                            }
                        }
                        MorphChip(theme: theme, title: "Лесенка", icon: "chart.line.uptrend.xyaxis",
                                  selected: false, haptics: hapticsOn) {
                            steps = [0, 1, 2, 3, 4, 5, 6, 7]
                        }
                        MorphChip(theme: theme, title: "Очистить", icon: "trash",
                                  selected: false, haptics: hapticsOn) {
                            steps = Array(repeating: -1, count: 8)
                        }
                    }
                    .padding(.vertical, 2)
                }

                PrimaryButton(theme: theme,
                              title: seqPlaying ? "Стоп" : "Играть петлю",
                              icon: seqPlaying ? "stop.fill" : "play.fill",
                              haptics: hapticsOn) {
                    if seqPlaying { stopSequencer() } else { startSequencer() }
                }
                audioErrorRow
            }
        }
    }

    private func stepButton(_ index: Int) -> some View {
        let note = steps[index]
        let isCurrent = seqPlaying && currentStep == index
        return Button {
            morphHapticSelection(enabled: hapticsOn)
            var nextNote = note + 1
            if nextNote > 7 { nextNote = -1 }
            steps[index] = nextNote
            if nextNote >= 0 { synth.play(note: nextNote, waveform: waveform) }
        } label: {
            VStack(spacing: 5) {
                Circle()
                    .fill(isCurrent
                          ? (theme.isNothing ? theme.red : theme.primary)
                          : theme.faint)
                    .frame(width: 8, height: 8)
                if note >= 0 {
                    Text(noteNames[note])
                        .font(theme.bodyFont(12, weight: .heavy))
                        .foregroundStyle(isCurrent ? theme.onPrimary : theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                } else {
                    Image(systemName: "minus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.muted)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 20, style: .continuous)
                    .fill(isCurrent
                          ? (theme.isNothing ? theme.text : theme.primary)
                          : (note >= 0 ? theme.surfaceContainerHigh : theme.surfaceContainerLow))
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 20, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: isCurrent ? 0 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(note >= 0 ? "Шаг \(index + 1), нота \(noteNames[note])" : "Шаг \(index + 1), пауза")
    }

    private func startSequencer() {
        seqPlaying = true
        currentStep = -1
        restartSequencerTimer()
        advanceStep()
    }

    private func stopSequencer() {
        seqPlaying = false
        currentStep = -1
        seqTimer?.invalidate()
        seqTimer = nil
    }

    private func restartSequencerTimer() {
        seqTimer?.invalidate()
        let interval = 60.0 / max(seqTempo, 1) / 2.0
        seqTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            DispatchQueue.main.async { advanceStep() }
        }
    }

    private func advanceStep() {
        guard seqPlaying else { return }
        currentStep = (currentStep + 1) % 8
        let note = steps[currentStep]
        if note >= 0 {
            synth.play(note: note, waveform: waveform)
        }
    }
}

// MARK: - Color helpers

private func labHex(_ color: Color) -> String {
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    let r = Int((min(max(red, 0), 1) * 255).rounded())
    let g = Int((min(max(green, 0), 1) * 255).rounded())
    let b = Int((min(max(blue, 0), 1) * 255).rounded())
    return String(format: "#%02X%02X%02X", r, g, b)
}

private func labHSB(_ color: Color) -> (hue: Double, saturation: Double, brightness: Double) {
    var hue: CGFloat = 0
    var saturation: CGFloat = 0
    var brightness: CGFloat = 0
    var alpha: CGFloat = 0
    UIColor(color).getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
    return (Double(hue), Double(saturation), Double(brightness))
}

private func labRandomColor() -> Color {
    Color(hue: Double.random(in: 0...1),
          saturation: Double.random(in: 0.55...0.95),
          brightness: Double.random(in: 0.75...1.0))
}

private func labMidiFrequency(midi: Int) -> Double {
    440.0 * pow(2.0, Double(midi - 69) / 12.0)
}

// MARK: - Share sheet

private struct LabActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

// MARK: - Synth engine (generated buffers, no samples, no crashes)

private final class SynthEngine: ObservableObject {
    @Published var errorMessage: String? = nil

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var started = false
    private var nextPlayer = 0
    private let sampleRate = 44100.0
    private var audioFormat: AVAudioFormat? = nil

    /// C major pentatonic, two octaves.
    private let frequencies: [Double] = [
        261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.25,
    ]

    func play(note: Int, waveform: LabWaveform) {
        guard note >= 0, note < frequencies.count else { return }
        playFrequency(frequencies[note], waveform: waveform)
    }

    func playFrequency(_ frequency: Double, waveform: LabWaveform) {
        guard frequency > 20, frequency < 12000 else { return }
        guard let buffer = toneBuffer(frequency: frequency, waveform: waveform,
                                      duration: 1.4, volume: 0.5) else { return }
        schedule(buffer)
    }

    func playChord(frequencies chordFrequencies: [Double], waveform: LabWaveform) {
        for (index, frequency) in chordFrequencies.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.03) { [weak self] in
                guard let self = self else { return }
                if let buffer = self.toneBuffer(frequency: frequency, waveform: waveform,
                                                duration: 1.8, volume: 0.34) {
                    self.schedule(buffer)
                }
            }
        }
    }

    func playClick(accent: Bool) {
        let frequency = accent ? 1568.0 : 1046.5
        guard let buffer = toneBuffer(frequency: frequency, waveform: .sine,
                                      duration: 0.09, volume: accent ? 0.55 : 0.38) else { return }
        schedule(buffer)
    }

    func playDrum(_ drum: LabDrum) {
        guard let buffer = drumBuffer(drum) else { return }
        schedule(buffer)
    }

    // MARK: Engine plumbing

    private func schedule(_ buffer: AVAudioPCMBuffer) {
        if !started {
            guard setup() else { return }
        }
        guard !players.isEmpty else { return }
        let player = players[nextPlayer % players.count]
        nextPlayer += 1
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
    }

    private func ensureFormat() -> AVAudioFormat? {
        if let existing = audioFormat { return existing }
        let created = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)
        audioFormat = created
        return created
    }

    private func setup() -> Bool {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            errorMessage = "Не удалось включить звук на этом устройстве."
            return false
        }
        guard let format = ensureFormat() else {
            errorMessage = "Не удалось создать аудиоформат."
            return false
        }
        if players.isEmpty {
            for _ in 0..<12 {
                let player = AVAudioPlayerNode()
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: format)
                players.append(player)
            }
        }
        do {
            try engine.start()
            started = true
            errorMessage = nil
            return true
        } catch {
            errorMessage = "Не удалось запустить аудиодвижок."
            return false
        }
    }

    // MARK: Buffer synthesis

    private func makeBuffer(duration: Double) -> (AVAudioPCMBuffer, UnsafeMutablePointer<Float>)? {
        guard let format = ensureFormat() else {
            errorMessage = "Не удалось создать аудиоформат."
            return nil
        }
        let frames = AVAudioFrameCount(sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channel = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frames
        return (buffer, channel)
    }

    private func waveSample(phase: Double, waveform: LabWaveform) -> Double {
        // phase in cycles
        let cycle = phase - floor(phase)
        switch waveform {
        case .sine:
            return sin(2 * Double.pi * phase)
                + 0.35 * sin(4 * Double.pi * phase)
                + 0.12 * sin(6 * Double.pi * phase)
        case .square:
            // softened square: fundamental + odd harmonics
            return sin(2 * Double.pi * phase)
                + 0.33 * sin(6 * Double.pi * phase)
                + 0.20 * sin(10 * Double.pi * phase)
        case .triangle:
            return 2.0 / Double.pi * asin(sin(2 * Double.pi * phase))
        case .saw:
            // softened saw: few harmonics
            return sin(2 * Double.pi * phase)
                + 0.50 * sin(4 * Double.pi * phase)
                + 0.33 * sin(6 * Double.pi * phase)
                + 0.25 * sin(8 * Double.pi * phase)
                - 0.0 * cycle
        }
    }

    private func toneBuffer(frequency: Double, waveform: LabWaveform,
                            duration: Double, volume: Double) -> AVAudioPCMBuffer? {
        guard let (buffer, channel) = makeBuffer(duration: duration) else { return nil }
        let frames = Int(buffer.frameLength)
        let decayRate = duration < 0.2 ? 34.0 : 3.2
        for i in 0..<frames {
            let t = Double(i) / sampleRate
            let envelope = exp(-decayRate * t) * min(1.0, t * 90.0)
            let sample = waveSample(phase: frequency * t, waveform: waveform)
            channel[i] = Float(volume * envelope * sample)
        }
        return buffer
    }

    private func drumBuffer(_ drum: LabDrum) -> AVAudioPCMBuffer? {
        let duration: Double
        switch drum {
        case .kick: duration = 0.45
        case .hat: duration = 0.12
        case .snare: duration = 0.28
        case .clap: duration = 0.35
        }
        guard let (buffer, channel) = makeBuffer(duration: duration) else { return nil }
        let frames = Int(buffer.frameLength)
        var phase = 0.0
        var previousNoise = 0.0
        for i in 0..<frames {
            let t = Double(i) / sampleRate
            let noise = Double.random(in: -1...1)
            var sample = 0.0
            switch drum {
            case .kick:
                // pitch sweep 150 -> 45 Hz
                let frequency = 45 + 105 * exp(-28 * t)
                phase += frequency / sampleRate
                sample = sin(2 * Double.pi * phase) * exp(-9 * t)
            case .hat:
                // high-passed noise, very short
                let highPassed = noise - previousNoise
                sample = highPassed * 0.5 * exp(-55 * t)
            case .snare:
                let highPassed = noise - 0.6 * previousNoise
                sample = highPassed * 0.55 * exp(-18 * t)
                    + sin(2 * Double.pi * 190 * t) * 0.35 * exp(-26 * t)
            case .clap:
                // three quick noise bursts
                var burst = 0.0
                for burstStart in [0.0, 0.03, 0.06] {
                    if t >= burstStart {
                        burst += exp(-90 * (t - burstStart))
                    }
                }
                let tail = t > 0.06 ? exp(-14 * (t - 0.06)) : 0
                sample = noise * 0.32 * min(burst, 1.4) + noise * 0.22 * tail
            }
            previousNoise = noise
            let attack = min(1.0, t * 400.0)
            channel[i] = Float(0.8 * attack * min(max(sample, -1), 1))
        }
        return buffer
    }
}
