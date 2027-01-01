import SwiftUI
import Combine
import AVFoundation
import UIKit

// MARK: - Particles

private struct Particle: Identifiable {
    let id = UUID()
    var pos: CGPoint          // normalized 0...1
    var vel: CGPoint          // normalized units per second
    var trail: [CGPoint] = []
    var hue: Double           // 0...1 palette position
    var life: Double = 1.0
}

private struct ShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

struct LabView: View {
    let theme: MorphTheme
    let prefs: Prefs

    @State private var particles: [Particle] = []
    @State private var speed: Double = 1.0
    @State private var size: Double = 1.0
    @State private var emitterAngle: Double = 0
    @State private var shareItem: ShareItem? = nil
    @State private var labVisible: Bool = false

    @StateObject private var synth = SynthEngine()
    @State private var steps: [Int] = [0, -1, 2, -1, 4, -1, 3, 2] // note index or -1
    @State private var playing: Bool = false
    @State private var currentStep: Int = -1
    @State private var tempo: Double = 112
    @State private var seqTimer: Timer? = nil

    private let ticker = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()
    private let noteNames = ["До", "Ре", "Ми", "Соль", "Ля", "До", "Ре", "Ми"]

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenTitle(theme: theme, title: "Лаборатория",
                                subtitle: "Частицы, звук и эксперименты")
                    particleCard
                    synthCard
                    sequencerCard
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .onReceive(ticker) { _ in stepParticles() }
        .onAppear { labVisible = true }
        .onDisappear { labVisible = false; stopSequencer() }
        .sheet(item: $shareItem) { item in
            ActivityView(items: [item.image])
        }
    }

    // MARK: Particle canvas

    private var particleCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Живой холст", icon: "sparkles")
                Text(theme.label("Веди пальцем по холсту — частицы потянутся за тобой."))
                    .font(theme.bodyFont(13))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)

                GeometryReader { geo in
                    particleCanvas(size: geo.size)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    spawn(at: CGPoint(x: value.location.x / max(geo.size.width, 1),
                                                      y: value.location.y / max(geo.size.height, 1)),
                                          count: 3, spread: 0.16)
                                }
                        )
                }
                .frame(height: 300)
                .clipShape(RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                        .stroke(theme.line, lineWidth: 1)
                )

                sliderRow(title: "Скорость", icon: "gauge.with.dots.needle.50percent",
                          value: $speed, range: 0.2...2.5)
                sliderRow(title: "Размер частиц", icon: "circle.dotted",
                          value: $size, range: 0.4...2.2)

                ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    MorphChip(theme: theme, title: "Вспышка", icon: "burst.fill",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        spawn(at: CGPoint(x: 0.5, y: 0.5), count: 70, spread: 0.55)
                    }
                    MorphChip(theme: theme, title: "Очистить", icon: "trash",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        particles.removeAll()
                    }
                    MorphChip(theme: theme, title: "Поделиться", icon: "square.and.arrow.up",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        shareSnapshot()
                    }
                }
                .padding(.vertical, 2)
                }
            }
        }
    }

    private func particleCanvas(size frameSize: CGSize) -> some View {
        Canvas { ctx, canvasSize in
            let bgRect = CGRect(origin: .zero, size: canvasSize)
            ctx.fill(Path(bgRect), with: .color(theme.isNothing ? theme.bg : theme.surface2))
            if theme.isNothing {
                // faint dot grid backdrop
                let step: CGFloat = 26
                var gx: CGFloat = step
                while gx < canvasSize.width {
                    var gy: CGFloat = step
                    while gy < canvasSize.height {
                        let r = CGRect(x: gx - 1.5, y: gy - 1.5, width: 3, height: 3)
                        ctx.fill(Path(ellipseIn: r), with: .color(theme.faint))
                        gy += step
                    }
                    gx += step
                }
            }
            for p in particles {
                let color = particleColor(p)
                // trail
                for (i, point) in p.trail.enumerated() {
                    let fade = Double(i + 1) / Double(max(p.trail.count, 1))
                    let d = CGFloat(2.0 + 5.0 * size * fade) * CGFloat(p.life)
                    let rect = CGRect(x: point.x * canvasSize.width - d / 2,
                                      y: point.y * canvasSize.height - d / 2,
                                      width: d, height: d)
                    ctx.fill(Path(ellipseIn: rect),
                             with: .color(color.opacity(0.10 + 0.35 * fade * p.life)))
                }
                let d = CGFloat(7.0 * size) * CGFloat(max(p.life, 0.15))
                let rect = CGRect(x: p.pos.x * canvasSize.width - d / 2,
                                  y: p.pos.y * canvasSize.height - d / 2,
                                  width: d, height: d)
                ctx.fill(Path(ellipseIn: rect), with: .color(color.opacity(p.life)))
            }
        }
        .frame(width: frameSize.width, height: frameSize.height)
    }

    private func particleColor(_ p: Particle) -> Color {
        if theme.isNothing {
            // monochrome with an occasional red particle
            return p.hue > 0.88 ? theme.red : theme.text
        }
        // blend between accent and secondary by hue position
        return p.hue < 0.5 ? theme.accent : theme.accent2
    }

    private func spawn(at point: CGPoint, count: Int, spread: Double) {
        for _ in 0..<count {
            let angle = Double.random(in: 0..<(2 * Double.pi))
            let magnitude = Double.random(in: 0.03...spread)
            let p = Particle(
                pos: point,
                vel: CGPoint(x: CGFloat(cos(angle) * magnitude),
                             y: CGFloat(sin(angle) * magnitude)),
                hue: Double.random(in: 0...1),
                life: 1.0
            )
            particles.append(p)
        }
        if particles.count > 240 {
            particles.removeFirst(particles.count - 240)
        }
    }

    private func stepParticles() {
        guard labVisible else { return }
        // gentle orbiting emitter keeps the canvas alive
        emitterAngle += 0.035 * speed
        if particles.count < 90 {
            let center = CGPoint(x: 0.5 + 0.30 * cos(emitterAngle),
                                 y: 0.5 + 0.30 * sin(emitterAngle * 1.3))
            spawn(at: center, count: 1, spread: 0.10)
        }
        let dt = 1.0 / 30.0 * speed
        var next: [Particle] = []
        next.reserveCapacity(particles.count)
        for var p in particles {
            p.trail.append(p.pos)
            if p.trail.count > 9 { p.trail.removeFirst() }
            // soft pull toward the centre + slight swirl
            let dx = 0.5 - p.pos.x
            let dy = 0.5 - p.pos.y
            p.vel.x += (dx * 0.10 - dy * 0.16) * CGFloat(dt)
            p.vel.y += (dy * 0.10 + dx * 0.16) * CGFloat(dt)
            p.vel.x *= 0.985
            p.vel.y *= 0.985
            p.pos.x += p.vel.x * CGFloat(dt)
            p.pos.y += p.vel.y * CGFloat(dt)
            if p.pos.x < 0.01 { p.pos.x = 0.01; p.vel.x = abs(p.vel.x) }
            if p.pos.x > 0.99 { p.pos.x = 0.99; p.vel.x = -abs(p.vel.x) }
            if p.pos.y < 0.01 { p.pos.y = 0.01; p.vel.y = abs(p.vel.y) }
            if p.pos.y > 0.99 { p.pos.y = 0.99; p.vel.y = -abs(p.vel.y) }
            p.life -= dt * 0.10
            if p.life > 0.02 { next.append(p) }
        }
        particles = next
    }

    @MainActor
    private func shareSnapshot() {
        let snapshot = particleCanvas(size: CGSize(width: 360, height: 360))
        let renderer = ImageRenderer(content: snapshot)
        renderer.scale = 3
        if let image = renderer.uiImage {
            shareItem = ShareItem(image: image)
        }
    }

    private func sliderRow(title: String, icon: String,
                           value: Binding<Double>,
                           range: ClosedRange<Double>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(theme.isNothing ? theme.text : theme.accent)
                .frame(width: 26)
            Text(theme.label(title))
                .font(theme.bodyFont(13, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.text)
                .frame(width: 118, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Slider(value: value, in: range)
                .tint(theme.isNothing ? theme.red : theme.accent)
        }
    }

    // MARK: Synth pads

    private var synthCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Синтезатор", icon: "pianokeys")
                Text(theme.label("Восемь нот пентатоники — фальшивить не получится."))
                    .font(theme.bodyFont(13))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                    GridItem(.flexible()), GridItem(.flexible())],
                          spacing: 10) {
                    ForEach(0..<8, id: \.self) { index in
                        padButton(index)
                    }
                }
                if let error = synth.errorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "speaker.slash.fill")
                            .foregroundStyle(theme.danger)
                        Text(error)
                            .font(theme.bodyFont(12))
                            .foregroundStyle(theme.muted)
                    }
                }
            }
        }
    }

    private func padButton(_ index: Int) -> some View {
        Button {
            morphHaptic(enabled: prefs.haptics.wrappedValue, style: .light)
            synth.play(note: index)
            spawn(at: CGPoint(x: 0.15 + 0.10 * Double(index), y: 0.85),
                  count: 8, spread: 0.25)
        } label: {
            ZStack {
                if theme.isMaterial {
                    BlobShape(phase: Double(index) * 0.8 + 0.4, wobble: 0.13)
                        .fill(padColor(index))
                } else {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(theme.line, lineWidth: 1)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(theme.surface2)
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
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Нота \(noteNames[index])")
    }

    private func padColor(_ index: Int) -> Color {
        let palette: [Color] = [
            theme.accent, theme.accent2,
            Color(red: 1.0, green: 0.72, blue: 0.25),
            Color(red: 1.0, green: 0.45, blue: 0.60),
            Color(red: 0.40, green: 0.80, blue: 1.0),
            Color(red: 0.62, green: 0.52, blue: 1.0),
            Color(red: 0.35, green: 0.90, blue: 0.60),
            Color(red: 1.0, green: 0.50, blue: 0.38),
        ]
        return palette[index % palette.count]
    }

    // MARK: Sequencer

    private var sequencerCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Секвенсор", icon: "waveform")
                Text(theme.label("Нажимай на шаги: нота меняется по кругу, после последней — пауза."))
                    .font(theme.bodyFont(13))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)

                HStack(spacing: 8) {
                    ForEach(0..<8, id: \.self) { index in
                        stepButton(index)
                    }
                }

                sliderRow(title: "Темп \(Int(tempo))", icon: "metronome.fill",
                          value: $tempo, range: 60...160)
                    .onChange(of: tempo) { _, _ in
                        if playing { restartSequencerTimer() }
                    }

                PrimaryButton(theme: theme,
                              title: playing ? "Стоп" : "Играть петлю",
                              icon: playing ? "stop.fill" : "play.fill",
                              haptics: prefs.haptics.wrappedValue) {
                    if playing { stopSequencer() } else { startSequencer() }
                }
            }
        }
    }

    private func stepButton(_ index: Int) -> some View {
        let note = steps[index]
        let isCurrent = playing && currentStep == index
        return Button {
            morphHapticSelection(enabled: prefs.haptics.wrappedValue)
            var next = note + 1
            if next > 7 { next = -1 }
            steps[index] = next
            if next >= 0 { synth.play(note: next) }
        } label: {
            VStack(spacing: 5) {
                Circle()
                    .fill(isCurrent
                          ? (theme.isNothing ? theme.red : theme.accent)
                          : theme.faint)
                    .frame(width: 8, height: 8)
                if note >= 0 {
                    Text(noteNames[note])
                        .font(theme.bodyFont(12, weight: .heavy))
                        .foregroundStyle(isCurrent ? theme.onAccent : theme.text)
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
                          ? (theme.isNothing ? theme.text : theme.accent)
                          : (note >= 0 ? theme.surface2 : theme.surface))
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 20, style: .continuous)
                    .stroke(theme.line, lineWidth: isCurrent ? 0 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(note >= 0 ? "Шаг \(index + 1), нота \(noteNames[note])" : "Шаг \(index + 1), пауза")
    }

    private func startSequencer() {
        playing = true
        currentStep = -1
        restartSequencerTimer()
        advanceStep()
    }

    private func stopSequencer() {
        playing = false
        currentStep = -1
        seqTimer?.invalidate()
        seqTimer = nil
    }

    private func restartSequencerTimer() {
        seqTimer?.invalidate()
        let interval = 60.0 / max(tempo, 1) / 2.0 // eighth notes
        seqTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            DispatchQueue.main.async { advanceStep() }
        }
    }

    private func advanceStep() {
        guard playing else { return }
        currentStep = (currentStep + 1) % 8
        let note = steps[currentStep]
        if note >= 0 {
            synth.play(note: note)
        }
    }
}

// MARK: - Share sheet

private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

// MARK: - Synth engine (generated buffers, no samples, no crashes)

final class SynthEngine: ObservableObject {
    @Published var errorMessage: String? = nil

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [AVAudioPCMBuffer?] = []
    private var started = false
    private var nextPlayer = 0

    /// C major pentatonic, two octaves.
    private let frequencies: [Double] = [
        261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33, 659.25,
    ]

    func play(note: Int) {
        guard note >= 0, note < frequencies.count else { return }
        if !started {
            guard setup() else { return }
        }
        guard !players.isEmpty, note < buffers.count,
              let buffer = buffers[note] else { return }
        let player = players[nextPlayer % players.count]
        nextPlayer += 1
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        player.play()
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

        let sampleRate = 44100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            errorMessage = "Не удалось создать аудиоформат."
            return false
        }

        for _ in 0..<8 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        buffers = frequencies.map { makeBuffer(frequency: $0, format: format, sampleRate: sampleRate) }

        do {
            try engine.start()
            started = true
            errorMessage = nil
            return true
        } catch {
            errorMessage = "Не удалось запустить аудиодвижок."
            players.removeAll()
            buffers.removeAll()
            return false
        }
    }

    private func makeBuffer(frequency: Double, format: AVAudioFormat,
                            sampleRate: Double) -> AVAudioPCMBuffer? {
        let duration = 1.4
        let frames = AVAudioFrameCount(sampleRate * duration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channel = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frames
        for i in 0..<Int(frames) {
            let t = Double(i) / sampleRate
            let envelope = exp(-3.2 * t) * min(1.0, t * 90.0) // soft attack, decay
            let fundamental = sin(2 * Double.pi * frequency * t)
            let harmonic = 0.35 * sin(2 * Double.pi * frequency * 2 * t)
            let third = 0.12 * sin(2 * Double.pi * frequency * 3 * t)
            channel[i] = Float(0.55 * envelope * (fundamental + harmonic + third))
        }
        return buffer
    }
}
