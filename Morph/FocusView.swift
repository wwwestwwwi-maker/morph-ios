import SwiftUI
import Combine
import UserNotifications

struct FocusView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store

    @State private var selectedMinutes: Int = 25
    @State private var customMinutes: Int = 25
    @State private var useCustom: Bool = false
    @State private var remaining: Int = 25 * 60
    @State private var running: Bool = false
    @State private var endDate: Date? = nil
    @State private var finished: Bool = false
    @State private var askedPermission: Bool = false

    private let presets = [5, 15, 25, 45, 60]
    private let ticker = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()
    private let notificationID = "morph.focus.done"

    private var totalSeconds: Int { max(1, (useCustom ? customMinutes : selectedMinutes) * 60) }
    private var progress: Double {
        1.0 - Double(remaining) / Double(totalSeconds)
    }
    private var timeText: String {
        let m = remaining / 60
        let s = remaining % 60
        return String(format: "%02d:%02d", m, s)
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenTitle(theme: theme, title: "Фокус",
                                subtitle: "Одна сессия — одна задача")
                    timerCard
                    presetsCard
                    statsCard
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .onReceive(ticker) { _ in tick() }
    }

    // MARK: Timer visual

    private var timerCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 22) {
            VStack(spacing: 18) {
                ZStack {
                    if theme.isNothing {
                        DotRing(progress: progress, dots: 60,
                                color: theme.text, dimColor: theme.faint,
                                red: theme.red)
                            .frame(width: 250, height: 250)
                        VStack(spacing: 10) {
                            FitDotText(text: timeText, maxWidth: 170, maxHeight: 52,
                                       color: theme.text, dimColor: theme.faint)
                            HStack(spacing: 6) {
                                Circle().fill(theme.red).frame(width: 7, height: 7)
                                Text(statusText.uppercased())
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .tracking(2)
                                    .foregroundStyle(theme.muted)
                            }
                        }
                    } else {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !running)) { context in
                            let t = context.date.timeIntervalSinceReferenceDate
                            ZStack {
                                BlobShape(phase: running ? t * 0.9 : 0.8, wobble: 0.10)
                                    .fill(theme.surface2)
                                    .frame(width: 252, height: 252)
                                BlobShape(phase: running ? t * 0.9 + 1.4 : 2.2, wobble: 0.10)
                                    .fill(
                                        LinearGradient(colors: [theme.accent, theme.accent2],
                                                       startPoint: .topLeading,
                                                       endPoint: .bottomTrailing)
                                    )
                                    .frame(width: 252, height: 252)
                                    .scaleEffect(0.25 + 0.75 * progress.clamped01)
                                    .opacity(0.92)
                            }
                        }
                        VStack(spacing: 6) {
                            Text(timeText)
                                .font(.system(size: 56, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.text)
                                .shadow(color: theme.bg.opacity(0.45), radius: 8)
                            Text(statusText)
                                .font(theme.bodyFont(14, weight: .bold))
                                .foregroundStyle(theme.text)
                                .shadow(color: theme.bg.opacity(0.45), radius: 6)
                        }
                    }
                }
                .frame(height: 262)

                if finished {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(theme.isNothing ? theme.red : theme.accent)
                        Text(theme.label("Сессия завершена. Отдохни немного."))
                            .font(theme.bodyFont(14, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                    }
                }

                HStack(spacing: 12) {
                    CircleIconButton(theme: theme, icon: "arrow.counterclockwise",
                                     haptics: prefs.haptics.wrappedValue) {
                        reset()
                    }
                    PrimaryButton(theme: theme,
                                  title: running ? "Пауза" : (remaining < totalSeconds && remaining > 0 ? "Продолжить" : "Старт"),
                                  icon: running ? "pause.fill" : "play.fill",
                                  haptics: prefs.haptics.wrappedValue) {
                        if running { pause() } else { start() }
                    }
                }
            }
        }
    }

    private var statusText: String {
        if finished { return "Готово" }
        if running { return "Идёт фокус" }
        if remaining < totalSeconds { return "На паузе" }
        return "Готов к старту"
    }

    // MARK: Presets

    private var presetsCard: some View {
        MorphCard(theme: theme) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Длительность", icon: "clock.fill")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(presets, id: \.self) { minutes in
                            MorphChip(theme: theme, title: "\(minutes) мин",
                                      selected: !useCustom && selectedMinutes == minutes,
                                      haptics: prefs.haptics.wrappedValue) {
                                useCustom = false
                                selectedMinutes = minutes
                                applyDuration()
                            }
                        }
                        MorphChip(theme: theme, title: "Своя",
                                  icon: "slider.horizontal.3",
                                  selected: useCustom,
                                  haptics: prefs.haptics.wrappedValue) {
                            useCustom = true
                            applyDuration()
                        }
                    }
                    .padding(.vertical, 2)
                }
                if useCustom {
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
                            FitDotText(text: "\(customMinutes)", maxWidth: 72, maxHeight: 36,
                                       color: theme.text, dimColor: theme.faint)
                        } else {
                            Text("\(customMinutes)")
                                .font(.system(size: 30, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.accent)
                        }
                        Stepper("", value: $customMinutes, in: 1...180)
                            .labelsHidden()
                            .onChange(of: customMinutes) { _, _ in
                                if useCustom { applyDuration() }
                            }
                    }
                }
            }
        }
    }

    private var statsCard: some View {
        MorphCard(theme: theme) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Статистика", icon: "chart.bar.fill")
                HStack(spacing: 12) {
                    stat(value: "\(store.focusSessionsToday)", title: "Сессий сегодня")
                    stat(value: "\(store.focusMinutesToday)", title: "Минут сегодня")
                }
                HStack(spacing: 12) {
                    stat(value: "\(store.focusSessionsTotal)", title: "Сессий всего")
                    stat(value: "\(store.focusMinutesTotal)", title: "Минут всего")
                }
            }
        }
    }

    private func stat(value: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if theme.isNothing {
                GeometryReader { geo in
                    FitDotText(text: value, maxWidth: geo.size.width, maxHeight: 28,
                               color: theme.text, dimColor: theme.faint)
                }
                .frame(height: 28)
            } else {
                Text(value)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Text(theme.label(title))
                .font(theme.bodyFont(12, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22, style: .continuous)
                .fill(theme.surface2)
        )
    }

    // MARK: Logic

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
        scheduleNotification(after: remaining)
    }

    private func pause() {
        tick()
        running = false
        endDate = nil
        cancelNotification()
    }

    private func reset() {
        running = false
        finished = false
        endDate = nil
        remaining = totalSeconds
        cancelNotification()
    }

    private func tick() {
        guard running, let end = endDate else { return }
        let left = Int(ceil(end.timeIntervalSinceNow))
        if left <= 0 {
            remaining = 0
            running = false
            endDate = nil
            finished = true
            store.addFocusSession(minutes: totalSeconds / 60)
            morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
        } else {
            remaining = left
        }
    }

    // MARK: Notifications (permission asked only on first timer start)

    private func requestPermissionIfNeeded() {
        guard !askedPermission else { return }
        askedPermission = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
            // Denial is fine: the timer still works inside the app.
        }
    }

    private func scheduleNotification(after seconds: Int) {
        cancelNotification()
        guard seconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Фокус завершён"
        content.body = "Сессия на \(totalSeconds / 60) мин закончилась. Сделай паузу."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds),
                                                        repeats: false)
        let request = UNNotificationRequest(identifier: notificationID,
                                            content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    private func cancelNotification() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [notificationID])
    }
}
