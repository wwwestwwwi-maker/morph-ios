import SwiftUI
import Combine
import UIKit
import AVFoundation
import UserNotifications

// MARK: - Focus (v2.0.0)
//
// Modes: Фокус / Пауза / Дыхание / Секундомер / Таймер.
// Pomodoro cycles (4 focus sessions -> long-break suggestion), daily goal
// ring + stepper, week chart, keep-awake, fullscreen, breathing patterns,
// generated ambient sounds (AVAudioEngine noise buffers), stopwatch with
// laps, separate countdown timer. Notifications + haptics + store stats.

struct FocusView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store

    // Mode: 0 focus, 1 break, 2 breathing, 3 stopwatch, 4 countdown timer.
    @State private var mode: Int = 0
    @State private var sessionIsBreak: Bool = false

    // Main pomodoro/break timer (v1 core, kept working).
    @State private var selectedMinutes: Int = 25
    @State private var breakMinutes: Int = 5
    @State private var customMinutes: Int = 25
    @State private var useCustom: Bool = false
    @State private var remaining: Int = 25 * 60
    @State private var running: Bool = false
    @State private var endDate: Date? = nil
    @State private var finished: Bool = false
    @State private var askedPermission: Bool = false
    @State private var showLongBreakHint: Bool = false
    @AppStorage("morph.focus.cycle") private var cycleCount: Int = 0
    @AppStorage("morph.focus.intention") private var intention: String = ""
    @AppStorage("morph.focus.autoBreak") private var autoBreak: Bool = false
    @AppStorage("morph.focus.autoFocus") private var autoFocus: Bool = false
    @AppStorage("morph.focus.keepAwake") private var keepAwake: Bool = false

    @State private var showFullscreen: Bool = false
    @State private var modeHint: String? = nil

    // Breathing.
    @State private var breathPattern: Int = 0 // 0: 4-4-4, 1: 4-7-8, 2: box 4-4-4-4
    @State private var breathRunning: Bool = false
    @State private var breathStart: Date? = nil
    @State private var breathPausedElapsed: Double = 0
    @State private var breathLastPhase: Int = -1
    @State private var breathCyclesDone: Int = 0

    // Stopwatch.
    @State private var swRunning: Bool = false
    @State private var swStart: Date? = nil
    @State private var swAccumulated: Double = 0
    @State private var swDisplay: Double = 0
    @State private var swLaps: [Double] = [] // lap durations, newest first
    @State private var swLapMark: Double = 0 // elapsed at last lap
    @State private var swCopied: Bool = false

    // Separate countdown timer.
    @State private var cdMinutes: Int = 10
    @State private var cdExtraSeconds: Int = 0
    @State private var cdRemaining: Int = 10 * 60
    @State private var cdRunning: Bool = false
    @State private var cdEndDate: Date? = nil
    @State private var cdFinished: Bool = false

    // Ambient sound.
    @StateObject private var ambient = AmbientPlayer()
    @State private var ambientChoice: Int = 0 // 0 off, 1 noise, 2 rain, 3 ocean, 4 wind
    @State private var ambientVolume: Double = 0.5

    private let focusPresets = [5, 15, 25, 45, 60]
    private let breakPresets = [3, 5, 10, 15, 20]
    private let countdownPresets = [1, 3, 5, 10, 15, 30, 60]
    private let ticker = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()
    private let notificationID = "morph.focus.done"
    private let countdownNotificationID = "morph.timer.done"

    private var haptics: Bool { prefs.haptics.wrappedValue }

    private var totalSeconds: Int {
        if sessionIsBreak { return max(1, breakMinutes * 60) }
        return max(1, (useCustom ? customMinutes : selectedMinutes) * 60)
    }
    private var progress: Double {
        1.0 - Double(remaining) / Double(totalSeconds)
    }
    private var timeText: String { Self.mmss(remaining) }
    private var statusText: String {
        if finished { return sessionIsBreak ? "Пауза окончена" : "Готово" }
        if running { return sessionIsBreak ? "Идёт пауза" : "Идёт фокус" }
        if remaining < totalSeconds { return "На паузе" }
        return sessionIsBreak ? "Готов отдохнуть" : "Готов к старту"
    }

    static func mmss(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        if clamped >= 3600 {
            return String(format: "%d:%02d:%02d",
                          clamped / 3600, (clamped % 3600) / 60, clamped % 60)
        }
        return String(format: "%02d:%02d", clamped / 60, clamped % 60)
    }

    // MARK: Body

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenTitle(theme: theme, title: "Фокус",
                                subtitle: "Одна сессия — одна задача")
                    SegmentedControl(theme: theme,
                                     options: ["Фокус", "Пауза", "Дыхание",
                                               "Секундомер", "Таймер"],
                                     selection: $mode, haptics: haptics)
                    if let hint = modeHint {
                        hintBanner(hint)
                    }
                    runningBanner
                    switch mode {
                    case 2:
                        breathingCard
                    case 3:
                        stopwatchCard
                    case 4:
                        countdownCard
                    default:
                        timerCard
                        presetsCard
                        cycleCard
                    }
                    goalCard
                    ambientCard
                    weekCard
                    statsCard
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .onReceive(ticker) { now in tick(now: now) }
        .onChange(of: mode) { _, newMode in handleModeChange(newMode) }
        .onChange(of: keepAwake) { _, enabled in
            UIApplication.shared.isIdleTimerDisabled = enabled
        }
        .onAppear {
            if keepAwake { UIApplication.shared.isIdleTimerDisabled = true }
        }
        .onDisappear {
            // Fullscreen sheet must not kill keep-awake / ambient sound.
            if !showFullscreen {
                UIApplication.shared.isIdleTimerDisabled = false
                ambient.stop()
                if ambientChoice != 0 { ambientChoice = 0 }
            }
        }
        .sheet(isPresented: $showFullscreen) {
            fullscreenView
        }
    }

    private func hintBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "info.circle.fill")
                .foregroundStyle(theme.isNothing ? theme.red : theme.secondary)
            Text(theme.label(text))
                .font(theme.bodyFont(13, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.text)
            Spacer()
            Button {
                modeHint = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(theme.muted)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20,
                                     style: .continuous)
            .fill(theme.isMaterial ? theme.secondaryContainer : theme.surface2))
    }

    /// Shown when a timer keeps running while the user is in another mode.
    @ViewBuilder
    private var runningBanner: some View {
        if running && mode >= 2 {
            Button {
                mode = sessionIsBreak ? 1 : 0
            } label: {
                HStack(spacing: 8) {
                    Circle().fill(theme.isNothing ? theme.red : theme.primary)
                        .frame(width: 8, height: 8)
                    Text(theme.label("\(sessionIsBreak ? "Пауза" : "Фокус") идёт: \(timeText) — вернуться"))
                        .font(theme.bodyFont(13, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.muted)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20,
                                             style: .continuous)
                    .fill(theme.isMaterial ? theme.primaryContainer : theme.surface2))
            }
            .buttonStyle(.plain)
        }
        if cdRunning && mode != 4 {
            Button {
                mode = 4
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "hourglass")
                        .foregroundStyle(theme.isNothing ? theme.red : theme.tertiary)
                    Text(theme.label("Таймер идёт: \(Self.mmss(cdRemaining)) — открыть"))
                        .font(theme.bodyFont(13, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.muted)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20,
                                             style: .continuous)
                    .fill(theme.isMaterial ? theme.tertiaryContainer : theme.surface2))
            }
            .buttonStyle(.plain)
        }
    }

    private func handleModeChange(_ newMode: Int) {
        guard newMode == 0 || newMode == 1 else { return }
        let wantBreak = newMode == 1
        if running && wantBreak != sessionIsBreak {
            // Don't silently switch the running session's kind.
            modeHint = "Сессия уже идёт. Сначала пауза или сброс."
            mode = sessionIsBreak ? 1 : 0
            return
        }
        if wantBreak != sessionIsBreak {
            sessionIsBreak = wantBreak
            finished = false
            showLongBreakHint = false
            remaining = totalSeconds
            endDate = nil
        }
    }

    // MARK: Main timer visual

    private var timerCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isMaterial
                      ? (sessionIsBreak ? theme.secondaryContainer
                         : theme.surfaceContainer)
                      : nil,
                  padding: 22) {
            VStack(spacing: 16) {
                if !intention.trimmingCharacters(in: .whitespaces).isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "scope")
                            .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
                        Text(theme.label(intention))
                            .font(theme.bodyFont(14, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                            .lineLimit(1)
                    }
                }
                ZStack {
                    if theme.isNothing {
                        DotRing(progress: progress, dots: 60,
                                color: theme.text, dimColor: theme.faint,
                                red: theme.red)
                            .frame(width: 250, height: 250)
                        VStack(spacing: 10) {
                            FitDotText(text: timeText, maxWidth: 175, maxHeight: 52,
                                       color: theme.text, dimColor: theme.faint)
                            HStack(spacing: 6) {
                                Circle().fill(theme.red).frame(width: 7, height: 7)
                                Text(statusText.uppercased())
                                    .font(.system(size: 11, weight: .semibold,
                                                  design: .monospaced))
                                    .tracking(2)
                                    .foregroundStyle(theme.muted)
                            }
                        }
                    } else {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0,
                                                paused: !running)) { context in
                            let t = context.date.timeIntervalSinceReferenceDate
                                * max(0.2, prefs.animSpeed.wrappedValue)
                            ZStack {
                                ExpressiveShape(kind: sessionIsBreak ? .clover : .cookie)
                                    .fill(theme.surfaceContainerHighest)
                                    .frame(width: 252, height: 252)
                                    .rotationEffect(.degrees(running ? t * 6 : 0))
                                BlobShape(phase: running ? t * 0.9 : 0.8, wobble: 0.10)
                                    .fill(sessionIsBreak ? theme.secondary
                                          : theme.primary)
                                    .frame(width: 252, height: 252)
                                    .scaleEffect(0.25 + 0.75 * progress.clamped01)
                                    .opacity(0.92)
                            }
                        }
                        VStack(spacing: 6) {
                            Text(timeText)
                                .font(.system(size: 56, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.onSurface)
                                .shadow(color: theme.bg.opacity(0.45), radius: 8)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(statusText)
                                .font(theme.bodyFont(14, weight: .bold))
                                .foregroundStyle(theme.onSurface)
                                .shadow(color: theme.bg.opacity(0.45), radius: 6)
                        }
                    }
                }
                .frame(height: 262)

                if theme.isMaterial {
                    WavyProgress(theme: theme, progress: progress,
                                 color: sessionIsBreak ? theme.secondary : theme.primary,
                                 height: 10)
                }

                if finished {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
                        Text(theme.label(sessionIsBreak
                             ? "Пауза окончена. Возвращаемся к делу."
                             : "Сессия завершена. Отдохни немного."))
                            .font(theme.bodyFont(14, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                    }
                }
                if showLongBreakHint {
                    longBreakSuggestion
                }

                HStack(spacing: 12) {
                    CircleIconButton(theme: theme, icon: "arrow.counterclockwise",
                                     haptics: haptics) {
                        reset()
                    }
                    PrimaryButton(theme: theme,
                                  title: running ? "Пауза"
                                      : (remaining < totalSeconds && remaining > 0
                                         ? "Продолжить" : "Старт"),
                                  icon: running ? "pause.fill" : "play.fill",
                                  haptics: haptics) {
                        if running { pause() } else { start() }
                    }
                    CircleIconButton(theme: theme,
                                     icon: "arrow.up.left.and.arrow.down.right",
                                     haptics: haptics) {
                        showFullscreen = true
                    }
                }
                HStack(spacing: 10) {
                    MorphChip(theme: theme, title: "+1 мин", icon: "plus",
                              selected: false, haptics: haptics) {
                        addMinute()
                    }
                    MorphChip(theme: theme, title: "Завершить", icon: "flag.fill",
                              selected: false, haptics: haptics) {
                        finishEarly()
                    }
                    MorphChip(theme: theme,
                              title: keepAwake ? "Экран не гаснет" : "Не гасить экран",
                              icon: keepAwake ? "eye.fill" : "eye.slash",
                              selected: keepAwake, haptics: haptics) {
                        keepAwake.toggle()
                    }
                }
            }
        }
    }

    private var longBreakSuggestion: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "cup.and.saucer.fill")
                    .foregroundStyle(theme.isNothing ? theme.red : theme.secondary)
                Text(theme.label("4 сессии подряд! Заслужил длинную паузу."))
                    .font(theme.bodyFont(14, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
            }
            HStack(spacing: 10) {
                MorphChip(theme: theme, title: "Пауза 20 мин", icon: "moon.fill",
                          selected: false, haptics: haptics) {
                    startBreak(minutes: 20)
                }
                MorphChip(theme: theme, title: "Пауза 30 мин", icon: "bed.double.fill",
                          selected: false, haptics: haptics) {
                    startBreak(minutes: 30)
                }
                MorphChip(theme: theme, title: "Пропустить",
                          selected: false, haptics: haptics) {
                    showLongBreakHint = false
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22,
                                     style: .continuous)
            .fill(theme.isMaterial ? theme.secondaryContainer : theme.surface2))
    }

    private func startBreak(minutes: Int) {
        showLongBreakHint = false
        breakMinutes = minutes
        sessionIsBreak = true
        mode = 1
        finished = false
        remaining = totalSeconds
        start()
    }

    // MARK: Presets / intention / auto toggles

    private var presetsCard: some View {
        MorphCard(theme: theme,
                  fill: theme.isMaterial ? theme.surfaceContainerLow : nil) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme,
                             title: sessionIsBreak ? "Длительность паузы" : "Длительность",
                             icon: "clock.fill")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(sessionIsBreak ? breakPresets : focusPresets,
                                id: \.self) { minutes in
                            MorphChip(theme: theme, title: "\(minutes) мин",
                                      selected: sessionIsBreak
                                          ? breakMinutes == minutes
                                          : (!useCustom && selectedMinutes == minutes),
                                      haptics: haptics) {
                                if sessionIsBreak {
                                    breakMinutes = minutes
                                } else {
                                    useCustom = false
                                    selectedMinutes = minutes
                                }
                                applyDuration()
                            }
                        }
                        if !sessionIsBreak {
                            MorphChip(theme: theme, title: "Своя",
                                      icon: "slider.horizontal.3",
                                      selected: useCustom, haptics: haptics) {
                                useCustom = true
                                applyDuration()
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                if useCustom && !sessionIsBreak {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.label("Свои минуты"))
                                .font(theme.bodyFont(15, weight: .bold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.text)
                            Text(theme.label("От 1 до 180"))
                                .font(theme.bodyFont(12))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.muted)
                        }
                        Spacer()
                        if theme.isNothing {
                            FitDotText(text: "\(customMinutes)",
                                       maxWidth: 72, maxHeight: 36,
                                       color: theme.text, dimColor: theme.faint)
                        } else {
                            Text("\(customMinutes)")
                                .font(.system(size: 30, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.primary)
                        }
                        Stepper("", value: $customMinutes, in: 1...180)
                            .labelsHidden()
                            .onChange(of: customMinutes) { _, _ in
                                if useCustom { applyDuration() }
                            }
                    }
                    MorphSlider(theme: theme,
                                value: Binding(
                                    get: { Double(customMinutes) },
                                    set: { customMinutes = Int($0.rounded()) }),
                                range: 1...180, step: 1)
                }
                Divider().background(theme.isNothing ? theme.line : theme.outlineVariant)
                VStack(alignment: .leading, spacing: 8) {
                    Text(theme.label("Намерение сессии"))
                        .font(theme.bodyFont(14, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    SearchPill(theme: theme, text: $intention,
                               placeholder: "Например: дописать отчёт")
                }
                toggleRow(title: "Автопауза после фокуса", icon: "cup.and.saucer.fill",
                          isOn: $autoBreak)
                toggleRow(title: "Автофокус после паузы", icon: "play.circle.fill",
                          isOn: $autoFocus)
                toggleRow(title: "Не гасить экран", icon: "eye.fill",
                          isOn: $keepAwake)
            }
        }
    }

    private func toggleRow(title: String, icon: String,
                           isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(theme.isNothing ? theme.text : theme.primary)
                .frame(width: 26)
            Text(theme.label(title))
                .font(theme.bodyFont(14, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.text)
            Spacer()
            MorphSwitch(theme: theme, isOn: isOn, icon: nil)
        }
    }

    // MARK: Pomodoro cycle

    private var cycleCard: some View {
        let inCycle = cycleCount % 4
        return MorphCard(theme: theme,
                         fill: theme.isMaterial ? theme.surfaceContainer : nil) {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(theme: theme, title: "Цикл помодоро",
                             icon: "arrow.triangle.2.circlepath")
                HStack(spacing: 14) {
                    HStack(spacing: 10) {
                        ForEach(0..<4, id: \.self) { index in
                            let done = index < inCycle
                                || (inCycle == 0 && cycleCount > 0 && finished
                                    && !sessionIsBreak)
                            if theme.isMaterial {
                                ShapeBadge(theme: theme,
                                           kind: done ? .cookie : .squircle,
                                           icon: done ? "checkmark" : "timer",
                                           fill: done ? theme.primary
                                               : theme.surfaceContainerHighest,
                                           fg: done ? theme.onPrimary
                                               : theme.onSurfaceVariant,
                                           size: 46)
                            } else {
                                ZStack {
                                    Circle()
                                        .stroke(theme.line, lineWidth: theme.isNothing ? 1 : 0)
                                        .frame(width: 40, height: 40)
                                    if done {
                                        Circle().fill(theme.red)
                                            .frame(width: 12, height: 12)
                                    }
                                }
                            }
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(cycleCount)")
                            .font(theme.isNothing
                                  ? .system(size: 24, weight: .bold, design: .monospaced)
                                  : .system(size: 28, weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.isNothing ? theme.text : theme.primary)
                        Text(theme.label("сессий в цикле всего"))
                            .font(theme.bodyFont(11, weight: .medium))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                }
                Text(theme.label(inCycle == 0 && cycleCount > 0
                     ? "Цикл закрыт. Дальше — длинная пауза или новый цикл."
                     : "После 4 сессий предложим длинную паузу на 20–30 минут."))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.onSurfaceVariant)
                if cycleCount > 0 {
                    MorphChip(theme: theme, title: "Сбросить цикл",
                              icon: "arrow.counterclockwise",
                              selected: false, haptics: haptics) {
                        cycleCount = 0
                        showLongBreakHint = false
                    }
                }
            }
        }
    }

    // MARK: Daily goal

    private var goalCard: some View {
        let goal = max(1, store.focusGoalMinutes)
        let goalProgress = min(1, Double(store.focusMinutesToday) / Double(goal))
        return MorphCard(theme: theme,
                         fill: theme.isMaterial ? theme.primaryContainer : nil) {
            HStack(spacing: 18) {
                ZStack {
                    if theme.isNothing {
                        DotRing(progress: goalProgress, dots: 40,
                                color: theme.text, dimColor: theme.faint,
                                red: theme.red)
                            .frame(width: 104, height: 104)
                        FitDotText(text: "\(Int(goalProgress * 100))%",
                                   maxWidth: 64, maxHeight: 30,
                                   color: theme.text, dimColor: theme.faint)
                    } else {
                        ExpressiveShape(kind: .flower)
                            .fill(theme.surfaceContainerHighest)
                            .frame(width: 104, height: 104)
                        ExpressiveShape(kind: .flower)
                            .fill(theme.primary)
                            .frame(width: 104, height: 104)
                            .scaleEffect(CGFloat(0.25 + 0.75 * goalProgress))
                        Text("\(Int(goalProgress * 100))%")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundStyle(goalProgress > 0.45
                                             ? theme.onPrimary
                                             : theme.onPrimaryContainer)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text(theme.label("Цель на сегодня"))
                        .font(theme.bodyFont(theme.isNothing ? 12 : 16, weight: .bold))
                        .tracking(theme.isNothing ? 2 : 0)
                        .foregroundStyle(theme.isNothing ? theme.muted
                                         : theme.onPrimaryContainer)
                    Text(theme.label("\(store.focusMinutesToday) из \(goal) мин"))
                        .font(theme.bodyFont(15, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.isNothing ? theme.text
                                         : theme.onPrimaryContainer)
                    if goalProgress >= 1 {
                        HStack(spacing: 6) {
                            Image(systemName: "trophy.fill")
                                .foregroundStyle(theme.isNothing ? theme.red
                                                 : theme.tertiary)
                            Text(theme.label("Цель достигнута"))
                                .font(theme.bodyFont(12, weight: .bold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.isNothing ? theme.text
                                                 : theme.onPrimaryContainer)
                        }
                    }
                    HStack(spacing: 10) {
                        MorphChip(theme: theme, title: "−15", icon: "minus",
                                  selected: false, haptics: haptics) {
                            store.setFocusGoal(max(15, goal - 15))
                        }
                        MorphChip(theme: theme, title: "+15", icon: "plus",
                                  selected: false, haptics: haptics) {
                            store.setFocusGoal(min(480, goal + 15))
                        }
                    }
                }
                Spacer()
            }
        }
    }

    // MARK: Ambient sounds

    private var ambientCard: some View {
        MorphCard(theme: theme,
                  fill: theme.isMaterial ? theme.surfaceContainerLow : nil) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Фоновые звуки",
                             icon: "speaker.wave.2.fill")
                ConnectedButtonGroup(
                    theme: theme,
                    items: [(icon: "speaker.slash.fill", title: "Выкл"),
                            (icon: "waveform", title: "Шум"),
                            (icon: "cloud.rain.fill", title: "Дождь"),
                            (icon: "water.waves", title: "Океан"),
                            (icon: "wind", title: "Ветер")],
                    selection: $ambientChoice, haptics: haptics)
                if ambientChoice != 0 {
                    HStack(spacing: 12) {
                        Image(systemName: "speaker.fill")
                            .foregroundStyle(theme.muted)
                        MorphSlider(theme: theme, value: $ambientVolume,
                                    range: 0...1, step: nil)
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundStyle(theme.isNothing ? theme.text : theme.primary)
                        Text("\(Int(ambientVolume * 100))%")
                            .font(theme.bodyFont(13, weight: .bold))
                            .foregroundStyle(theme.text)
                            .frame(width: 44, alignment: .trailing)
                    }
                    if ambient.isPlaying {
                        HStack(spacing: 8) {
                            ExpressiveLoading(theme: theme, size: 22)
                            Text(theme.label("Звук генерируется на устройстве, без сети."))
                                .font(theme.bodyFont(12))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.muted)
                        }
                    }
                }
                if let errorText = ambient.errorText {
                    Text(theme.label(errorText))
                        .font(theme.bodyFont(12, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.isNothing ? theme.red : theme.errorColor)
                }
            }
        }
        .onChange(of: ambientChoice) { _, choice in
            ambient.play(kind: choice, volume: Float(ambientVolume))
        }
        .onChange(of: ambientVolume) { _, volume in
            ambient.setVolume(Float(volume))
        }
    }

    // MARK: Week chart + stats

    private var weekCard: some View {
        let week = store.weekFocus
        let maxMinutes = max(1, week.map { $0.minutes }.max() ?? 1)
        let total = week.reduce(0) { $0 + $1.minutes }
        let best = week.map { $0.minutes }.max() ?? 0
        let activeDays = week.filter { $0.minutes > 0 }.count
        return MorphCard(theme: theme,
                         fill: theme.isMaterial ? theme.surfaceContainer : nil) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Фокус за неделю",
                             icon: "chart.bar.fill")
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(week.enumerated()), id: \.offset) { pair in
                        let entry = pair.element
                        let isToday = pair.offset == week.count - 1
                        let fraction = CGFloat(entry.minutes) / CGFloat(maxMinutes)
                        VStack(spacing: 6) {
                            Text("\(entry.minutes)")
                                .font(theme.bodyFont(11, weight: .bold))
                                .foregroundStyle(isToday
                                    ? (theme.isNothing ? theme.red : theme.primary)
                                    : theme.muted)
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(theme.isMaterial
                                          ? theme.surfaceContainerHighest
                                          : theme.surface2)
                                    .frame(height: 84)
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isToday
                                          ? (theme.isNothing ? theme.red : theme.primary)
                                          : (theme.isNothing ? theme.text.opacity(0.55)
                                             : theme.tertiary.opacity(0.65)))
                                    .frame(height: max(6, 84 * fraction))
                            }
                            Text(theme.label(weekdayShort(dayKey: entry.day)))
                                .font(theme.bodyFont(11,
                                                     weight: isToday ? .heavy : .semibold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(isToday ? theme.text : theme.muted)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                Text(theme.label("Всего \(total) мин · рекорд дня \(best) · активных дней \(activeDays) из 7"))
                    .font(theme.bodyFont(12, weight: .medium))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.onSurfaceVariant)
            }
        }
    }

    private func weekdayShort(dayKey: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        guard let date = f.date(from: dayKey) else { return "·" }
        let out = DateFormatter()
        out.locale = Locale(identifier: "ru_RU")
        out.dateFormat = "EEEEEE"
        return out.string(from: date).capitalized
    }

    private var statsCard: some View {
        MorphCard(theme: theme,
                  fill: theme.isMaterial ? theme.surfaceContainerLow : nil) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Статистика",
                             icon: "chart.bar.xaxis")
                HStack(spacing: 12) {
                    StatCard(theme: theme, icon: "play.circle.fill",
                             title: "Сессий сегодня",
                             value: "\(store.focusSessionsToday)",
                             subtitle: "минут: \(store.focusMinutesToday)",
                             kind: .cookie)
                    StatCard(theme: theme, icon: "timer",
                             title: "Минут сегодня",
                             value: "\(store.focusMinutesToday)",
                             subtitle: "цель: \(store.focusGoalMinutes)",
                             kind: .clover)
                }
                HStack(spacing: 12) {
                    StatCard(theme: theme, icon: "infinity",
                             title: "Сессий всего",
                             value: "\(store.focusSessionsTotal)",
                             subtitle: "за всё время", kind: .flower)
                    StatCard(theme: theme, icon: "hourglass",
                             title: "Минут всего",
                             value: "\(store.focusMinutesTotal)",
                             subtitle: "это \(store.focusMinutesTotal / 60) ч "
                                 + "\(store.focusMinutesTotal % 60) мин",
                             kind: .squircle)
                }
            }
        }
    }

    // MARK: Breathing (4-4-4 / 4-7-8 / box), timeline-derived, smooth

    private var breathPhases: [(label: String, seconds: Double)] {
        switch breathPattern {
        case 1: return [("Вдох", 4), ("Задержка", 7), ("Выдох", 8)]
        case 2: return [("Вдох", 4), ("Задержка", 4), ("Выдох", 4), ("Пауза", 4)]
        default: return [("Вдох", 4), ("Задержка", 4), ("Выдох", 4)]
        }
    }
    private var breathCycleSeconds: Double {
        breathPhases.reduce(0) { $0 + $1.seconds }
    }

    /// Elapsed breathing time accounting for pauses.
    private func breathElapsed(at date: Date) -> Double {
        if breathRunning, let start = breathStart {
            return breathPausedElapsed + date.timeIntervalSince(start)
        }
        return breathPausedElapsed
    }

    /// (phase index, phase progress 0...1, completed cycles, scale 0.62...1)
    private func breathState(at date: Date)
        -> (phase: Int, progress: Double, cycles: Int, scale: Double) {
        let phases = breathPhases
        let cycle = max(1, breathCycleSeconds)
        let elapsed = max(0, breathElapsed(at: date))
        let cycles = Int(elapsed / cycle)
        var position = elapsed - Double(cycles) * cycle
        for (index, phase) in phases.enumerated() {
            if position < phase.seconds {
                let p = position / phase.seconds
                let scale: Double
                switch index {
                case 0: scale = 0.62 + 0.38 * easeInOut(p)          // inhale grows
                case 1: scale = breathPattern == 1 || breathPattern == 2 ? 1.0 : 1.0
                case 2: scale = 1.0 - 0.38 * easeInOut(p)           // exhale shrinks
                default: scale = 0.62                               // box pause
                }
                return (index, p, cycles, scale)
            }
            position -= phase.seconds
        }
        return (0, 0, cycles, 0.62)
    }

    private func easeInOut(_ p: Double) -> Double {
        let clamped = min(1, max(0, p))
        return clamped * clamped * (3 - 2 * clamped)
    }

    private var breathingCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isMaterial ? theme.tertiaryContainer : nil,
                  padding: 22) {
            VStack(spacing: 16) {
                SectionTitle(theme: theme, title: "Дыхание", icon: "lungs.fill")
                SegmentedControl(theme: theme,
                                 options: ["4-4-4", "4-7-8", "Квадрат"],
                                 selection: $breathPattern, haptics: haptics)
                TimelineView(.animation(minimumInterval: 1.0 / 30.0,
                                        paused: !breathRunning)) { context in
                    let state = breathState(at: context.date)
                    let phase = breathPhases[min(state.phase, breathPhases.count - 1)]
                    let secondsLeft = max(1, Int(ceil(phase.seconds
                                                      * (1 - state.progress))))
                    VStack(spacing: 14) {
                        ZStack {
                            if theme.isNothing {
                                DotRing(progress: state.progress, dots: 48,
                                        color: theme.text, dimColor: theme.faint,
                                        red: theme.red)
                                    .frame(width: 240, height: 240)
                                Circle()
                                    .stroke(theme.text.opacity(0.5), lineWidth: 2)
                                    .frame(width: 150, height: 150)
                                    .scaleEffect(CGFloat(state.scale))
                                Circle().fill(theme.red)
                                    .frame(width: 12, height: 12)
                                    .scaleEffect(CGFloat(state.scale))
                            } else {
                                ExpressiveShape(kind: .flower)
                                    .fill(theme.tertiary.opacity(0.30))
                                    .frame(width: 240, height: 240)
                                    .scaleEffect(CGFloat(state.scale))
                                ExpressiveShape(kind: .cookie)
                                    .fill(theme.tertiary)
                                    .frame(width: 190, height: 190)
                                    .scaleEffect(CGFloat(state.scale))
                                Text("\(secondsLeft)")
                                    .font(.system(size: 54, weight: .heavy,
                                                  design: .rounded))
                                    .foregroundStyle(theme.onTertiary)
                            }
                        }
                        .frame(height: 248)
                        if theme.isNothing {
                            FitDotText(text: "\(secondsLeft)",
                                       maxWidth: 60, maxHeight: 40,
                                       color: theme.text, dimColor: theme.faint)
                        }
                        Text(theme.label(breathRunning || breathPausedElapsed > 0
                             ? phase.label : "Нажми старт и дыши в ритме фигуры"))
                            .font(theme.bodyFont(18, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.isNothing ? theme.text
                                             : theme.onTertiaryContainer)
                        Text(theme.label("Циклов завершено: \(state.cycles)"))
                            .font(theme.bodyFont(13, weight: .medium))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.isNothing ? theme.muted
                                             : theme.onTertiaryContainer.opacity(0.75))
                    }
                }
                HStack(spacing: 12) {
                    CircleIconButton(theme: theme, icon: "arrow.counterclockwise",
                                     haptics: haptics) {
                        resetBreathing()
                    }
                    PrimaryButton(theme: theme,
                                  title: breathRunning ? "Пауза"
                                      : (breathPausedElapsed > 0 ? "Продолжить" : "Старт"),
                                  icon: breathRunning ? "pause.fill" : "play.fill",
                                  haptics: haptics) {
                        toggleBreathing()
                    }
                }
                Text(theme.label(breathPattern == 1
                     ? "4-7-8: вдох 4, задержка 7, выдох 8. Сильно успокаивает."
                     : breathPattern == 2
                     ? "Квадратное дыхание: все фазы по 4 секунды."
                     : "4-4-4: вдох, задержка и выдох по 4 секунды."))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.isNothing ? theme.muted
                                     : theme.onTertiaryContainer.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
        }
        .onChange(of: breathPattern) { _, _ in resetBreathing() }
    }

    private func toggleBreathing() {
        if breathRunning {
            breathPausedElapsed = breathElapsed(at: Date())
            breathRunning = false
            breathStart = nil
        } else {
            breathStart = Date()
            breathRunning = true
            breathLastPhase = -1
        }
    }

    private func resetBreathing() {
        breathRunning = false
        breathStart = nil
        breathPausedElapsed = 0
        breathLastPhase = -1
        breathCyclesDone = 0
    }

    // MARK: Stopwatch with laps

    private var stopwatchCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isMaterial ? theme.surfaceContainer : nil,
                  padding: 22) {
            VStack(spacing: 16) {
                SectionTitle(theme: theme, title: "Секундомер", icon: "stopwatch")
                ZStack {
                    if theme.isNothing {
                        DotRing(progress: (swDisplay.truncatingRemainder(dividingBy: 60)) / 60,
                                dots: 60, color: theme.text,
                                dimColor: theme.faint, red: theme.red)
                            .frame(width: 240, height: 240)
                        VStack(spacing: 8) {
                            FitDotText(text: Self.stopwatchText(swDisplay),
                                       maxWidth: 185, maxHeight: 48,
                                       color: theme.text, dimColor: theme.faint)
                            Text(swRunning ? "ИДЁТ" : "ПАУЗА")
                                .font(.system(size: 11, weight: .semibold,
                                              design: .monospaced))
                                .tracking(2)
                                .foregroundStyle(theme.muted)
                        }
                    } else {
                        ExpressiveShape(kind: .semicircle)
                            .fill(theme.primaryContainer)
                            .frame(width: 240, height: 240)
                            .rotationEffect(.degrees(
                                (swDisplay.truncatingRemainder(dividingBy: 60)) * 6))
                        VStack(spacing: 4) {
                            Text(Self.stopwatchText(swDisplay))
                                .font(.system(size: 46, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.onPrimaryContainer)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(swRunning ? "Идёт" : "На паузе")
                                .font(theme.bodyFont(13, weight: .bold))
                                .foregroundStyle(theme.onPrimaryContainer.opacity(0.75))
                        }
                    }
                }
                .frame(height: 248)
                HStack(spacing: 12) {
                    CircleIconButton(theme: theme, icon: "arrow.counterclockwise",
                                     haptics: haptics) {
                        resetStopwatch()
                    }
                    PrimaryButton(theme: theme,
                                  title: swRunning ? "Пауза"
                                      : (swDisplay > 0 ? "Продолжить" : "Старт"),
                                  icon: swRunning ? "pause.fill" : "play.fill",
                                  haptics: haptics) {
                        toggleStopwatch()
                    }
                    CircleIconButton(theme: theme, icon: "flag.fill",
                                     filled: swRunning, haptics: haptics) {
                        lapStopwatch()
                    }
                }
                if !swLaps.isEmpty {
                    lapsList
                } else {
                    Text(theme.label("Флажок — круг. Лучший и худший подсветятся."))
                        .font(theme.bodyFont(12))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.onSurfaceVariant)
                }
            }
        }
    }

    private var lapsList: some View {
        let best = swLaps.min() ?? 0
        let worst = swLaps.max() ?? 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(theme.label("Круги: \(swLaps.count)"))
                    .font(theme.bodyFont(14, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                Spacer()
                MorphChip(theme: theme,
                          title: swCopied ? "Скопировано" : "Копировать",
                          icon: swCopied ? "checkmark" : "doc.on.doc",
                          selected: swCopied, haptics: haptics) {
                    copyLaps()
                }
            }
            ForEach(Array(swLaps.enumerated()), id: \.offset) { pair in
                let lapNumber = swLaps.count - pair.offset
                let duration = pair.element
                let isBest = swLaps.count >= 2 && duration == best
                let isWorst = swLaps.count >= 2 && duration == worst && worst != best
                HStack(spacing: 10) {
                    Text(theme.label("Круг \(lapNumber)"))
                        .font(theme.bodyFont(13, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    if isBest {
                        lapTag(icon: "trophy.fill", text: "лучший",
                               color: theme.isNothing ? theme.red : theme.primary)
                    }
                    if isWorst {
                        lapTag(icon: "tortoise.fill", text: "худший",
                               color: theme.isNothing ? theme.muted : theme.errorColor)
                    }
                    Spacer()
                    Text(Self.stopwatchText(duration))
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundStyle(isBest
                            ? (theme.isNothing ? theme.red : theme.primary)
                            : theme.text)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: theme.isNothing ? 10 : 16,
                                             style: .continuous)
                    .fill(theme.isMaterial
                          ? (isBest ? theme.primaryContainer
                             : theme.surfaceContainerHighest)
                          : theme.surface2))
            }
            Text(theme.label("Средний круг: \(Self.stopwatchText(swLaps.reduce(0, +) / Double(max(1, swLaps.count))))"))
                .font(theme.bodyFont(12, weight: .medium))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
        }
    }

    private func lapTag(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 10, weight: .bold))
            Text(theme.label(text))
                .font(theme.bodyFont(10, weight: .bold))
                .tracking(theme.labelTracking)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.14)))
    }

    static func stopwatchText(_ seconds: Double) -> String {
        let total = max(0, seconds)
        let minutes = Int(total) / 60
        let secs = Int(total) % 60
        let tenths = Int((total - floor(total)) * 10)
        if minutes >= 60 {
            return String(format: "%d:%02d:%02d.%d",
                          minutes / 60, minutes % 60, secs, tenths)
        }
        return String(format: "%02d:%02d.%d", minutes, secs, tenths)
    }

    private func toggleStopwatch() {
        if swRunning {
            swAccumulated = swDisplay
            swRunning = false
            swStart = nil
        } else {
            swStart = Date()
            swRunning = true
        }
    }

    private func lapStopwatch() {
        guard swRunning || swDisplay > 0 else { return }
        let lapDuration = swDisplay - swLapMark
        guard lapDuration > 0.05 else { return }
        swLaps.insert(lapDuration, at: 0)
        swLapMark = swDisplay
        morphHapticSelection(enabled: haptics)
    }

    private func resetStopwatch() {
        swRunning = false
        swStart = nil
        swAccumulated = 0
        swDisplay = 0
        swLaps = []
        swLapMark = 0
        swCopied = false
    }

    private func copyLaps() {
        let lines = swLaps.enumerated().map { pair in
            "Круг \(swLaps.count - pair.offset): \(Self.stopwatchText(pair.element))"
        }
        UIPasteboard.general.string = lines.reversed().joined(separator: "\n")
        swCopied = true
    }

    // MARK: Separate countdown timer

    private var countdownTotal: Int { max(1, cdMinutes * 60 + cdExtraSeconds) }
    private var countdownProgress: Double {
        1.0 - Double(cdRemaining) / Double(countdownTotal)
    }

    private var countdownCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isMaterial ? theme.surfaceContainer : nil,
                  padding: 22) {
            VStack(spacing: 16) {
                SectionTitle(theme: theme, title: "Таймер", icon: "hourglass")
                ZStack {
                    if theme.isNothing {
                        DotRing(progress: countdownProgress, dots: 60,
                                color: theme.text, dimColor: theme.faint,
                                red: theme.red)
                            .frame(width: 240, height: 240)
                        VStack(spacing: 8) {
                            FitDotText(text: Self.mmss(cdRemaining),
                                       maxWidth: 175, maxHeight: 52,
                                       color: theme.text, dimColor: theme.faint)
                            Text(cdFinished ? "ГОТОВО"
                                 : cdRunning ? "ИДЁТ" : "ГОТОВ")
                                .font(.system(size: 11, weight: .semibold,
                                              design: .monospaced))
                                .tracking(2)
                                .foregroundStyle(theme.muted)
                        }
                    } else {
                        ExpressiveShape(kind: .arch)
                            .fill(theme.tertiaryContainer)
                            .frame(width: 240, height: 240)
                        BlobShape(phase: cdRunning ? 1.6 : 0.6, wobble: 0.10)
                            .fill(theme.tertiary)
                            .frame(width: 240, height: 240)
                            .scaleEffect(0.25 + 0.75 * countdownProgress.clamped01)
                            .opacity(0.9)
                        VStack(spacing: 4) {
                            Text(Self.mmss(cdRemaining))
                                .font(.system(size: 52, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.onSurface)
                                .shadow(color: theme.bg.opacity(0.45), radius: 8)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(cdFinished ? "Готово"
                                 : cdRunning ? "Идёт" : "Готов к старту")
                                .font(theme.bodyFont(13, weight: .bold))
                                .foregroundStyle(theme.onSurface)
                                .shadow(color: theme.bg.opacity(0.45), radius: 6)
                        }
                    }
                }
                .frame(height: 248)
                if theme.isMaterial {
                    WavyProgress(theme: theme, progress: countdownProgress,
                                 color: theme.tertiary, height: 10)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(countdownPresets, id: \.self) { minutes in
                            MorphChip(theme: theme, title: "\(minutes) мин",
                                      selected: cdMinutes == minutes
                                          && cdExtraSeconds == 0,
                                      haptics: haptics) {
                                guard !cdRunning else { return }
                                cdMinutes = minutes
                                cdExtraSeconds = 0
                                cdFinished = false
                                cdRemaining = countdownTotal
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.label("Минуты"))
                            .font(theme.bodyFont(13, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                        Text(theme.label("0–180"))
                            .font(theme.bodyFont(11))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                    Spacer()
                    Text("\(cdMinutes)")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.isNothing ? theme.text : theme.tertiary)
                    Stepper("", value: $cdMinutes, in: 0...180)
                        .labelsHidden()
                        .onChange(of: cdMinutes) { _, _ in
                            if !cdRunning {
                                cdFinished = false
                                cdRemaining = countdownTotal
                            }
                        }
                }
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.label("Секунды"))
                            .font(theme.bodyFont(13, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                        Text(theme.label("шаг 15"))
                            .font(theme.bodyFont(11))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                    Spacer()
                    Text("\(cdExtraSeconds)")
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.isNothing ? theme.text : theme.tertiary)
                    Stepper("", value: $cdExtraSeconds, in: 0...45, step: 15)
                        .labelsHidden()
                        .onChange(of: cdExtraSeconds) { _, _ in
                            if !cdRunning {
                                cdFinished = false
                                cdRemaining = countdownTotal
                            }
                        }
                }
                HStack(spacing: 12) {
                    CircleIconButton(theme: theme, icon: "arrow.counterclockwise",
                                     haptics: haptics) {
                        resetCountdown()
                    }
                    PrimaryButton(theme: theme,
                                  title: cdRunning ? "Пауза"
                                      : (cdRemaining < countdownTotal && cdRemaining > 0
                                         ? "Продолжить" : "Старт"),
                                  icon: cdRunning ? "pause.fill" : "play.fill",
                                  haptics: haptics) {
                        if cdRunning { pauseCountdown() } else { startCountdown() }
                    }
                    CircleIconButton(theme: theme,
                                     icon: "arrow.up.left.and.arrow.down.right",
                                     haptics: haptics) {
                        showFullscreen = true
                    }
                }
                Text(theme.label("Таймер не пишется в статистику фокуса, но пришлёт уведомление."))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.onSurfaceVariant)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func startCountdown() {
        if cdRemaining <= 0 || cdFinished {
            cdRemaining = countdownTotal
            cdFinished = false
        }
        cdRunning = true
        cdEndDate = Date().addingTimeInterval(TimeInterval(cdRemaining))
        requestPermissionIfNeeded()
        scheduleNotification(id: countdownNotificationID,
                             title: "Таймер завершён",
                             body: "Отсчёт на \(Self.mmss(countdownTotal)) закончился.",
                             after: cdRemaining)
    }

    private func pauseCountdown() {
        if let end = cdEndDate {
            cdRemaining = max(0, Int(ceil(end.timeIntervalSinceNow)))
        }
        cdRunning = false
        cdEndDate = nil
        cancelNotification(id: countdownNotificationID)
    }

    private func resetCountdown() {
        cdRunning = false
        cdFinished = false
        cdEndDate = nil
        cdRemaining = countdownTotal
        cancelNotification(id: countdownNotificationID)
    }

    // MARK: Fullscreen focus (tap to close)

    private var fullscreenView: some View {
        TimelineView(.periodic(from: Date(), by: 0.25)) { _ in
            fullscreenContent
        }
    }

    private var fullscreenContent: some View {
        let displayText: String
        let displayStatus: String
        let displayProgress: Double
        switch mode {
        case 3:
            displayText = Self.stopwatchText(swDisplay)
            displayStatus = swRunning ? "Секундомер идёт" : "Секундомер на паузе"
            displayProgress = (swDisplay.truncatingRemainder(dividingBy: 60)) / 60
        case 4:
            displayText = Self.mmss(cdRemaining)
            displayStatus = cdFinished ? "Таймер готов"
                : cdRunning ? "Таймер идёт" : "Таймер на паузе"
            displayProgress = countdownProgress
        case 2:
            let state = breathState(at: Date())
            displayText = breathPhases[min(state.phase, breathPhases.count - 1)].label
            displayStatus = "Циклов: \(state.cycles)"
            displayProgress = state.progress
        default:
            displayText = timeText
            displayStatus = statusText
            displayProgress = progress
        }
        return ZStack {
            theme.bg.ignoresSafeArea()
            VStack(spacing: 24) {
                Spacer()
                if theme.isNothing {
                    DotRing(progress: displayProgress, dots: 72,
                            color: theme.text, dimColor: theme.faint, red: theme.red)
                        .frame(width: 300, height: 300)
                        .overlay {
                            if mode == 2 {
                                Text(displayText.uppercased())
                                    .font(.system(size: 22, weight: .bold,
                                                  design: .monospaced))
                                    .tracking(3)
                                    .foregroundStyle(theme.text)
                            } else {
                                FitDotText(text: displayText, maxWidth: 215,
                                           maxHeight: 64, color: theme.text,
                                           dimColor: theme.faint)
                            }
                        }
                } else {
                    ZStack {
                        ExpressiveShape(kind: .cookie)
                            .fill(theme.primaryContainer)
                            .frame(width: 300, height: 300)
                        BlobShape(phase: 1.2, wobble: 0.10)
                            .fill(theme.primary)
                            .frame(width: 300, height: 300)
                            .scaleEffect(0.3 + 0.7 * displayProgress.clamped01)
                            .opacity(0.9)
                        Text(displayText)
                            .font(.system(size: mode == 2 ? 40 : 64,
                                          weight: .heavy, design: .rounded))
                            .foregroundStyle(theme.onSurface)
                            .shadow(color: theme.bg.opacity(0.5), radius: 10)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .padding(.horizontal, 24)
                    }
                }
                VStack(spacing: 8) {
                    Text(theme.label(displayStatus))
                        .font(theme.bodyFont(17, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    if !intention.trimmingCharacters(in: .whitespaces).isEmpty
                        && mode <= 1 {
                        Text(theme.label(intention))
                            .font(theme.bodyFont(14, weight: .medium))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                    Text(theme.label("Нажми в любом месте, чтобы закрыть"))
                        .font(theme.bodyFont(12))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.onSurfaceVariant)
                }
                Spacer()
            }
            .padding(24)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            morphHaptic(enabled: haptics)
            showFullscreen = false
        }
        .presentationDetents([.large])
    }

    // MARK: Main timer logic

    private func applyDuration() {
        guard !running else { return }
        finished = false
        remaining = totalSeconds
        endDate = nil
    }

    private func start() {
        if remaining <= 0 || finished {
            remaining = totalSeconds
            finished = false
        }
        running = true
        endDate = Date().addingTimeInterval(TimeInterval(remaining))
        requestPermissionIfNeeded()
        scheduleNotification(
            id: notificationID,
            title: sessionIsBreak ? "Пауза завершена" : "Фокус завершён",
            body: sessionIsBreak
                ? "Отдых окончен. Можно возвращаться к делу."
                : "Сессия на \(totalSeconds / 60) мин закончилась. Сделай паузу.",
            after: remaining)
    }

    private func pause() {
        tick(now: Date())
        running = false
        endDate = nil
        cancelNotification(id: notificationID)
    }

    private func reset() {
        running = false
        finished = false
        showLongBreakHint = false
        endDate = nil
        remaining = totalSeconds
        cancelNotification(id: notificationID)
    }

    private func addMinute() {
        remaining += 60
        if running {
            endDate = Date().addingTimeInterval(TimeInterval(remaining))
            scheduleNotification(
                id: notificationID,
                title: sessionIsBreak ? "Пауза завершена" : "Фокус завершён",
                body: sessionIsBreak
                    ? "Отдых окончен. Можно возвращаться к делу."
                    : "Сессия закончилась. Сделай паузу.",
                after: remaining)
        }
        finished = false
    }

    /// Finish now; count elapsed whole minutes for focus sessions.
    private func finishEarly() {
        let elapsed = totalSeconds - remaining
        let wasBreak = sessionIsBreak
        running = false
        endDate = nil
        finished = true
        remaining = 0
        cancelNotification(id: notificationID)
        morphHapticSuccess(enabled: haptics)
        if !wasBreak {
            let minutes = elapsed / 60
            if minutes >= 1 {
                store.addFocusSession(minutes: minutes)
                cycleCount += 1
                if cycleCount % 4 == 0 { showLongBreakHint = true }
            }
        }
    }

    private func completeSession() {
        let wasBreak = sessionIsBreak
        remaining = 0
        running = false
        endDate = nil
        finished = true
        morphHapticSuccess(enabled: haptics)
        if wasBreak {
            if autoFocus {
                sessionIsBreak = false
                mode = 0
                finished = false
                remaining = totalSeconds
                start()
            }
        } else {
            store.addFocusSession(minutes: totalSeconds / 60)
            cycleCount += 1
            if cycleCount % 4 == 0 {
                showLongBreakHint = true
            } else if autoBreak {
                startBreak(minutes: breakMinutes)
            }
        }
    }

    private func tick(now: Date) {
        // Main pomodoro / break timer.
        if running, let end = endDate {
            let left = Int(ceil(end.timeIntervalSince(now)))
            if left <= 0 {
                completeSession()
            } else {
                remaining = left
            }
        }
        // Separate countdown timer.
        if cdRunning, let end = cdEndDate {
            let left = Int(ceil(end.timeIntervalSince(now)))
            if left <= 0 {
                cdRemaining = 0
                cdRunning = false
                cdEndDate = nil
                cdFinished = true
                morphHapticSuccess(enabled: haptics)
            } else {
                cdRemaining = left
            }
        }
        // Stopwatch display.
        if swRunning, let start = swStart {
            swDisplay = swAccumulated + now.timeIntervalSince(start)
        }
        // Breathing phase-change haptics + cycle counter.
        if breathRunning {
            let state = breathState(at: now)
            if state.phase != breathLastPhase {
                if breathLastPhase != -1 {
                    morphHaptic(enabled: haptics, style: .light)
                }
                breathLastPhase = state.phase
            }
            breathCyclesDone = state.cycles
        }
    }

    // MARK: Notifications (permission asked only on first timer start)

    private func requestPermissionIfNeeded() {
        guard !askedPermission else { return }
        askedPermission = true
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in
                // Denial is fine: timers still work inside the app.
            }
    }

    private func scheduleNotification(id: String, title: String,
                                      body: String, after seconds: Int) {
        cancelNotification(id: id)
        guard seconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(seconds), repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content,
                                            trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    private func cancelNotification(id: String) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [id])
    }
}

// MARK: - Ambient sound generator (offline, generated noise buffers)
//
// kind: 0 off, 1 brown noise, 2 rain (filtered noise + patter modulation),
// 3 ocean (brown noise, slow swell), 4 wind (filtered noise, slow gusts).
// All failures are graceful: errorText is shown, the app keeps working.

final class AmbientPlayer: ObservableObject {
    @Published private(set) var isPlaying: Bool = false
    @Published private(set) var errorText: String? = nil

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var attached = false
    private var currentKind: Int = 0

    func play(kind: Int, volume: Float) {
        if kind == 0 {
            stop()
            return
        }
        if kind == currentKind && isPlaying {
            setVolume(volume)
            return
        }
        stopEngineOnly()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default,
                                    options: [.mixWithOthers])
            try session.setActive(true, options: [])
        } catch {
            errorText = "Не удалось включить звук. Попробуй ещё раз."
            return
        }
        guard let buffer = makeBuffer(kind: kind) else {
            errorText = "Не удалось сгенерировать звук."
            return
        }
        if !attached {
            engine.attach(player)
            attached = true
        }
        engine.connect(player, to: engine.mainMixerNode, format: buffer.format)
        player.volume = min(1, max(0, volume))
        do {
            try engine.start()
        } catch {
            errorText = "Аудиодвижок не запустился."
            return
        }
        player.scheduleBuffer(buffer, at: nil, options: .loops,
                              completionHandler: nil)
        player.play()
        currentKind = kind
        isPlaying = true
        errorText = nil
    }

    func setVolume(_ volume: Float) {
        player.volume = min(1, max(0, volume))
    }

    func stop() {
        stopEngineOnly()
        currentKind = 0
        try? AVAudioSession.sharedInstance()
            .setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private func stopEngineOnly() {
        if player.isPlaying { player.stop() }
        if engine.isRunning { engine.stop() }
        isPlaying = false
    }

    /// 8-second looping mono buffer at 44.1 kHz, ends crossfaded to avoid clicks.
    private func makeBuffer(kind: Int) -> AVAudioPCMBuffer? {
        let sampleRate = 44100.0
        let seconds = 8.0
        let frames = Int(sampleRate * seconds)
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate,
                                         channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format,
                                            frameCapacity: AVAudioFrameCount(frames)),
              let channel = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = AVAudioFrameCount(frames)

        // Deterministic pseudo-random source (no arc4random dependency issues).
        var seed: UInt64 = 0x9E3779B97F4A7C15 ^ UInt64(kind &* 2654435761)
        func nextWhite() -> Double {
            seed ^= seed << 13
            seed ^= seed >> 7
            seed ^= seed << 17
            let unit = Double(seed % 2000000) / 1000000.0 // 0...2
            return unit - 1.0
        }

        var brown = 0.0
        var lowpass = 0.0
        var samples = [Double](repeating: 0, count: frames)
        for i in 0..<frames {
            let white = nextWhite()
            brown = (brown + 0.02 * white) / 1.02
            let t = Double(i) / sampleRate
            let value: Double
            switch kind {
            case 2: // rain: brighter filtered noise, fast patter
                lowpass += 0.18 * (white - lowpass)
                let patter = 0.82 + 0.18 * sin(2 * Double.pi * 7.3 * t)
                    * sin(2 * Double.pi * 1.7 * t)
                value = (lowpass * 1.6 + white * 0.12) * patter
            case 3: // ocean: brown noise, slow swell every ~8 s
                let swell = 0.45 + 0.55 * (0.5 + 0.5 * sin(2 * Double.pi * t / 8.0
                                                           - Double.pi / 2))
                value = brown * 3.2 * swell
            case 4: // wind: heavily filtered noise, slow gusts
                lowpass += 0.03 * (white - lowpass)
                let gust = 0.55 + 0.45 * sin(2 * Double.pi * t / 8.0)
                    * sin(2 * Double.pi * t / 3.1 + 1.3)
                value = lowpass * 4.5 * max(0.15, gust)
            default: // brown noise
                value = brown * 3.2
            }
            samples[i] = value
        }
        // Normalize softly and crossfade loop ends (0.25 s).
        let peak = samples.map { abs($0) }.max() ?? 1
        let gain = peak > 0.001 ? min(1.0, 0.72 / peak) : 1.0
        let fade = Int(sampleRate * 0.25)
        for i in 0..<frames {
            var v = samples[i] * gain
            if i < fade {
                let mix = Double(i) / Double(fade)
                v = v * mix + samples[frames - fade + i] * gain * (1 - mix)
            }
            channel[i] = Float(min(0.95, max(-0.95, v)))
        }
        return buffer
    }
}
