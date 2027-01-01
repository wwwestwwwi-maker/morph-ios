import SwiftUI
import UIKit

// MARK: - Home (v2.0.0)
//
// Blocks (each can be hidden in edit mode, persisted via @AppStorage):
// header+greeting variants, live clock + day progress, battery, style hero,
// stats, today (habits/tasks toggles), quote/idea of the day, mini calendar,
// week activity chart, sunrise/sunset (Moscow, approximate), moon phase,
// New Year countdown, quick-action grid + FAB menu.

struct HomeView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @Binding var selectedTab: Int
    @EnvironmentObject private var store: Store

    @State private var showSettings = false
    @State private var editMode = false
    @State private var quoteOffset = 0
    @State private var quoteCopied = false
    @State private var selectedDay: Int? = nil

    // Persisted block visibility (edit mode).
    @AppStorage("morph.home.showClock") private var showClock = true
    @AppStorage("morph.home.showStyle") private var showStyle = true
    @AppStorage("morph.home.showStats") private var showStats = true
    @AppStorage("morph.home.showToday") private var showToday = true
    @AppStorage("morph.home.showQuote") private var showQuote = true
    @AppStorage("morph.home.showCalendar") private var showCalendar = true
    @AppStorage("morph.home.showWeek") private var showWeek = true
    @AppStorage("morph.home.showSun") private var showSun = true
    @AppStorage("morph.home.showCountdown") private var showCountdown = true
    @AppStorage("morph.home.showQuick") private var showQuick = true

    private var haptics: Bool { prefs.haptics.wrappedValue }

    // MARK: Greeting variants (deterministic by day + time of day)

    private var greeting: String {
        let cal = Calendar.current
        let now = Date()
        let hour = cal.component(.hour, from: now)
        let daySeed = cal.ordinality(of: .day, in: .year, for: now) ?? 1
        let variants: [String]
        switch hour {
        case 5..<12:
            variants = ["Доброе утро", "Утро доброе, Тима", "С новым днём", "Проснулся — уже победа"]
        case 12..<18:
            variants = ["Добрый день", "День в разгаре", "Привет, Тима", "Хорошего дня"]
        case 18..<23:
            variants = ["Добрый вечер", "Вечер добрый", "Как прошёл день?", "Время выдохнуть"]
        default:
            variants = ["Доброй ночи", "Ночь — время идей", "Ещё не спишь?", "Тихая ночь, Тима"]
        }
        return variants[daySeed % variants.count]
    }

    private var dateText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "EEEE, d MMMM"
        return f.string(from: Date()).capitalized
    }

    private var dayMetaText: String {
        let cal = Calendar.current
        let now = Date()
        let dayOfYear = cal.ordinality(of: .day, in: .year, for: now) ?? 1
        let week = cal.component(.weekOfYear, from: now)
        let daysInYear = cal.range(of: .day, in: .year, for: now)?.count ?? 365
        return "День \(dayOfYear) из \(daysInYear) · неделя \(week)"
    }

    // MARK: Body

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                theme.bg.ignoresSafeArea()
                if theme.isMaterial {
                    decorativeBlobs
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        if editMode { editCard }
                        if showClock { clockCard }
                        if showStyle { styleHero }
                        if showStats { statsGrid }
                        if showToday { todayCard }
                        if showQuote { quoteCard }
                        if showCalendar { calendarCard }
                        if showWeek { weekCard }
                        if showSun { sunCard }
                        if showCountdown { countdownCard }
                        if showQuick { quickActions }
                        Spacer(minLength: 72)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
                fabMenu
                    .padding(.trailing, 18)
                    .padding(.bottom, 14)
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showSettings) {
                SettingsView(theme: theme, prefs: prefs)
                    .environmentObject(store)
            }
            .onAppear {
                UIDevice.current.isBatteryMonitoringEnabled = true
            }
            .onDisappear {
                UIDevice.current.isBatteryMonitoringEnabled = false
            }
        }
    }

    private var decorativeBlobs: some View {
        ZStack {
            BlobShape(phase: 0.8, wobble: 0.16)
                .fill(theme.primary.opacity(0.14))
                .frame(width: 300, height: 300)
                .offset(x: 150, y: -330)
            BlobShape(phase: 2.6, wobble: 0.18)
                .fill(theme.tertiary.opacity(0.12))
                .frame(width: 240, height: 240)
                .offset(x: -170, y: 300)
            ExpressiveShape(kind: .flower)
                .fill(theme.secondaryContainer.opacity(0.55))
                .frame(width: 150, height: 150)
                .offset(x: 175, y: 420)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var fabMenu: some View {
        FABMenu(theme: theme, icon: "plus",
                items: [(icon: "timer", title: "Фокус"),
                        (icon: "checklist", title: "Новая задача"),
                        (icon: "note.text", title: "Новая заметка"),
                        (icon: "wrench.and.screwdriver.fill", title: "Инструменты"),
                        (icon: "gearshape.fill", title: "Настройки")],
                haptics: haptics) { index in
            switch index {
            case 0: selectedTab = 1
            case 1: selectedTab = 2
            case 2: selectedTab = 3
            case 3: selectedTab = 5
            default: showSettings = true
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if theme.isNothing {
                    DotText(text: "MORPH", dot: 4.5, color: theme.text,
                            dimColor: theme.faint)
                } else {
                    HStack(spacing: 8) {
                        ShapeBadge(theme: theme, kind: .cookie, icon: "sparkles",
                                   fill: theme.primary, fg: theme.onPrimary, size: 34)
                        Text("MORPH")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .tracking(4)
                            .foregroundStyle(theme.primary)
                    }
                }
                Text(theme.label(greeting))
                    .font(theme.titleFont(theme.isNothing ? 24 : 30))
                    .tracking(theme.isNothing ? 1.5 : 0)
                    .foregroundStyle(theme.text)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                Text(theme.label(dateText))
                    .font(theme.bodyFont(13, weight: .medium))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                Text(theme.label(dayMetaText))
                    .font(theme.bodyFont(11, weight: .medium))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.onSurfaceVariant)
            }
            Spacer()
            VStack(spacing: 10) {
                CircleIconButton(theme: theme, icon: "gearshape.fill",
                                 haptics: haptics) {
                    showSettings = true
                }
                CircleIconButton(theme: theme,
                                 icon: editMode ? "checkmark" : "slider.horizontal.3",
                                 filled: editMode,
                                 haptics: haptics) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        editMode.toggle()
                    }
                }
            }
        }
    }

    // MARK: Edit mode (hide/show blocks)

    private var editCard: some View {
        MorphCard(theme: theme, fill: theme.isMaterial ? theme.surfaceContainerHigh : nil) {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(theme: theme, title: "Блоки главной", icon: "rectangle.3.group.fill")
                Text(theme.label("Выключи лишнее — выбор сохранится."))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                editRow("Часы и батарея", icon: "clock.fill", isOn: $showClock)
                editRow("Стиль интерфейса", icon: "wand.and.stars", isOn: $showStyle)
                editRow("Статистика", icon: "chart.bar.fill", isOn: $showStats)
                editRow("Сегодня: дела и привычки", icon: "checklist", isOn: $showToday)
                editRow("Идея дня", icon: "lightbulb.fill", isOn: $showQuote)
                editRow("Календарь", icon: "calendar", isOn: $showCalendar)
                editRow("Неделя активности", icon: "chart.bar.xaxis", isOn: $showWeek)
                editRow("Солнце и луна", icon: "sun.max.fill", isOn: $showSun)
                editRow("Обратный отсчёт", icon: "party.popper.fill", isOn: $showCountdown)
                editRow("Быстрые действия", icon: "bolt.fill", isOn: $showQuick)
                MorphChip(theme: theme, title: "Показать всё", icon: "eye.fill",
                          selected: false, haptics: haptics) {
                    showClock = true; showStyle = true; showStats = true
                    showToday = true; showQuote = true; showCalendar = true
                    showWeek = true; showSun = true; showCountdown = true
                    showQuick = true
                }
            }
        }
    }

    private func editRow(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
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

    // MARK: Clock + day progress + battery

    private var clockCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isMaterial ? theme.primaryContainer : nil,
                  padding: 22) {
            TimelineView(.periodic(from: Date(), by: 1)) { context in
                let now = context.date
                VStack(alignment: .leading, spacing: 12) {
                    if theme.isNothing {
                        GeometryReader { geo in
                            FitDotText(text: timeString(now),
                                       maxWidth: geo.size.width, maxHeight: 74,
                                       color: theme.text,
                                       dimColor: theme.faint)
                        }
                        .frame(height: 74)
                        HStack(spacing: 8) {
                            Circle().fill(theme.red).frame(width: 7, height: 7)
                            Text("СЕКУНДЫ \(secondsString(now))")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .tracking(2)
                                .foregroundStyle(theme.muted)
                            Spacer()
                            batteryPill
                        }
                    } else {
                        HStack(alignment: .top) {
                            Text(timeString(now))
                                .font(.system(size: 72, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.onPrimaryContainer)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                            Spacer()
                            ShapeBadge(theme: theme, kind: shapeKindFromPrefs,
                                       icon: "clock.fill",
                                       fill: theme.primary, fg: theme.onPrimary,
                                       size: 54)
                        }
                        HStack(spacing: 8) {
                            Text("Секунды: \(secondsString(now))")
                                .font(theme.bodyFont(14, weight: .semibold))
                                .foregroundStyle(theme.onPrimaryContainer.opacity(0.75))
                            Spacer()
                            batteryPill
                        }
                    }
                    // Day progress
                    let dayProgress = dayProgressFraction(now)
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(theme.label("День прошёл на \(Int(dayProgress * 100))%"))
                                .font(theme.bodyFont(12, weight: .bold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.isNothing ? theme.muted
                                                 : theme.onPrimaryContainer.opacity(0.85))
                            Spacer()
                            Text(theme.label("Осталось \(hoursLeftText(now))"))
                                .font(theme.bodyFont(12, weight: .medium))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.isNothing ? theme.muted
                                                 : theme.onPrimaryContainer.opacity(0.7))
                        }
                        if theme.isNothing {
                            Capsule().fill(theme.faint).frame(height: 6)
                                .overlay(alignment: .leading) {
                                    GeometryReader { geo in
                                        Capsule().fill(theme.red)
                                            .frame(width: geo.size.width * CGFloat(dayProgress))
                                    }
                                }
                        } else {
                            WavyProgress(theme: theme, progress: dayProgress,
                                         color: theme.primary, height: 12)
                        }
                    }
                }
            }
        }
    }

    private var shapeKindFromPrefs: ExpressiveShapeKind {
        let kinds: [ExpressiveShapeKind] = [.cookie, .clover, .pill, .arch,
                                            .semicircle, .diamond, .flower,
                                            .bun, .blob, .squircle]
        let idx = min(max(prefs.shapeStyle.wrappedValue, 0), kinds.count - 1)
        return kinds[idx]
    }

    private var batteryPill: some View {
        let level = UIDevice.current.batteryLevel
        let state = UIDevice.current.batteryState
        let charging = state == .charging || state == .full
        let pct = level < 0 ? nil : Int((level * 100).rounded())
        let icon: String
        if charging {
            icon = "battery.100percent.bolt"
        } else if let pct = pct {
            switch pct {
            case 0..<13: icon = "battery.0percent"
            case 13..<38: icon = "battery.25percent"
            case 38..<63: icon = "battery.50percent"
            case 63..<88: icon = "battery.75percent"
            default: icon = "battery.100percent"
            }
        } else {
            icon = "battery.50percent"
        }
        let low = (pct ?? 100) <= 20 && !charging
        let fg: Color = theme.isNothing
            ? (low ? theme.red : theme.text)
            : (low ? theme.errorColor : theme.onPrimaryContainer)
        return HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
            Text(pct.map { "\($0)%" } ?? "—%")
                .font(theme.bodyFont(13, weight: .bold))
            if charging {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 10, weight: .bold))
            }
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(theme.isNothing ? theme.surface2
                                   : theme.surfaceContainerHighest.opacity(0.65)))
        .accessibilityLabel(pct.map { "Батарея \($0) процентов" } ?? "Батарея неизвестна")
    }

    private func dayProgressFraction(_ date: Date) -> Double {
        let cal = Calendar.current
        let start = cal.startOfDay(for: date)
        return min(1, max(0, date.timeIntervalSince(start) / 86400))
    }

    private func hoursLeftText(_ date: Date) -> String {
        let cal = Calendar.current
        let start = cal.startOfDay(for: date)
        let left = max(0, 86400 - date.timeIntervalSince(start))
        let h = Int(left) / 3600
        let m = (Int(left) % 3600) / 60
        return h > 0 ? "\(h) ч \(m) мин" : "\(m) мин"
    }

    // MARK: Style hero

    private var styleHero: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isMaterial ? theme.surfaceContainer : nil) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Стиль интерфейса", icon: "wand.and.stars")
                Text(theme.label(theme.isNothing
                     ? "Монохром, точки и красный акцент. Одно нажатие — и всё приложение другое."
                     : "Material 3 Expressive: контейнеры, формы и волнистый прогресс. Или строгий Nothing."))
                    .font(theme.bodyFont(13))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.onSurfaceVariant)
                StyleToggle(theme: theme, style: prefs.style, haptics: haptics)
                if theme.isMaterial {
                    Divider().background(theme.outlineVariant)
                    HStack {
                        Text("Цвет акцента")
                            .font(theme.bodyFont(14, weight: .bold))
                            .foregroundStyle(theme.text)
                        Spacer()
                        if prefs.useCustomAccent.wrappedValue {
                            MorphChip(theme: theme, title: "Свой цвет",
                                      icon: "paintpalette.fill",
                                      selected: true, haptics: haptics) {
                                showSettings = true
                            }
                        }
                    }
                    AccentPicker(theme: theme, accent: prefs.accent, haptics: haptics)
                }
                Divider().background(theme.isNothing ? theme.line : theme.outlineVariant)
                HStack(spacing: 12) {
                    Image(systemName: prefs.dark.wrappedValue ? "moon.fill" : "sun.max.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(theme.isNothing ? theme.text : theme.secondary)
                        .frame(width: 26)
                    Text(theme.label(prefs.dark.wrappedValue ? "Тёмная тема" : "Светлая тема"))
                        .font(theme.bodyFont(14, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                    Spacer()
                    MorphSwitch(theme: theme, isOn: prefs.dark, icon: "moon.fill")
                }
            }
        }
    }

    // MARK: Stats

    private var habitsDoneTodayCount: Int {
        store.habits.filter { $0.isDone(on: Date()) }.count
    }

    private var statsGrid: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                StatCard(theme: theme, icon: "checkmark.circle.fill",
                         title: "Дел сегодня", value: "\(store.tasksDoneToday)",
                         subtitle: "осталось: \(store.activeTasks)", kind: .cookie)
                StatCard(theme: theme, icon: "timer",
                         title: "Минут фокуса", value: "\(store.focusMinutesToday)",
                         subtitle: "цель: \(store.focusGoalMinutes) мин", kind: .clover)
            }
            HStack(spacing: 12) {
                StatCard(theme: theme, icon: "flame.fill",
                         title: "Серия привычек", value: "\(store.bestStreak)",
                         subtitle: "сегодня: \(habitsDoneTodayCount)/\(store.habits.count)",
                         kind: .flower)
                StatCard(theme: theme, icon: "note.text",
                         title: "Заметок", value: "\(store.notes.count)",
                         subtitle: "активных дел: \(store.activeTasks)", kind: .squircle)
            }
            if store.focusGoalMinutes > 0 {
                let goalProgress = Double(store.focusMinutesToday)
                    / Double(max(1, store.focusGoalMinutes))
                MorphCard(theme: theme,
                          fill: theme.isMaterial ? theme.secondaryContainer : nil,
                          padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(theme.label("Цель фокуса на сегодня"))
                                .font(theme.bodyFont(13, weight: .bold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.isNothing ? theme.text
                                                 : theme.onSecondaryContainer)
                            Spacer()
                            Text("\(min(100, Int(goalProgress * 100)))%")
                                .font(theme.bodyFont(13, weight: .heavy))
                                .foregroundStyle(theme.isNothing ? theme.red : theme.secondary)
                        }
                        if theme.isNothing {
                            Capsule().fill(theme.faint).frame(height: 6)
                                .overlay(alignment: .leading) {
                                    GeometryReader { geo in
                                        Capsule().fill(theme.red)
                                            .frame(width: geo.size.width
                                                   * CGFloat(min(1, goalProgress)))
                                    }
                                }
                        } else {
                            WavyProgress(theme: theme,
                                         progress: min(1, goalProgress),
                                         color: theme.secondary, height: 10)
                        }
                    }
                }
            }
        }
    }

    // MARK: Today (toggle habits & tasks right from home)

    private var todayCard: some View {
        MorphCard(theme: theme,
                  fill: theme.isMaterial ? theme.surfaceContainerLow : nil) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionTitle(theme: theme, title: "Сегодня", icon: "sun.max.fill")
                    MorphChip(theme: theme, title: "Все дела", icon: "arrow.right",
                              selected: false, haptics: haptics) {
                        selectedTab = 2
                    }
                }
                if store.habits.isEmpty && store.tasks.isEmpty {
                    EmptyState(theme: theme, icon: "checklist",
                               title: "Пока пусто",
                               subtitle: "Добавь задачу или привычку во вкладке «Дела».")
                } else {
                    ForEach(store.habits.prefix(4)) { habit in
                        todayRow(icon: "flame.fill",
                                 title: habit.title,
                                 subtitle: habit.streak > 0
                                     ? "серия \(habit.streak) дн." : "привычка",
                                 done: habit.isDone(on: Date())) {
                            morphHapticSuccess(enabled: haptics)
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                store.toggleHabitToday(habit)
                            }
                        }
                    }
                    ForEach(Array(store.tasks.filter { !$0.done }.prefix(3))) { task in
                        todayRow(icon: task.priority >= 2
                                     ? "exclamationmark.circle.fill" : "circle",
                                 title: task.title,
                                 subtitle: task.priority >= 2 ? "важное дело" : "дело",
                                 done: false) {
                            morphHapticSuccess(enabled: haptics)
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                store.toggleTask(task)
                            }
                        }
                    }
                    if store.activeTasks == 0 && !store.tasks.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
                            Text(theme.label("Все дела закрыты. Красота."))
                                .font(theme.bodyFont(13, weight: .bold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.text)
                        }
                    }
                }
            }
        }
    }

    private func todayRow(icon: String, title: String, subtitle: String,
                          done: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if theme.isMaterial {
                    ShapeBadge(theme: theme, kind: done ? .cookie : .squircle,
                               icon: done ? "checkmark" : icon,
                               fill: done ? theme.primary : theme.surfaceContainerHighest,
                               fg: done ? theme.onPrimary : theme.onSurfaceVariant,
                               size: 42)
                } else {
                    ZStack {
                        Circle().stroke(theme.line, lineWidth: theme.isNothing ? 1 : 0)
                            .frame(width: 34, height: 34)
                        Image(systemName: done ? "checkmark" : icon)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(done ? theme.red : theme.text)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.label(title))
                        .font(theme.bodyFont(15, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(done ? theme.muted : theme.text)
                        .strikethrough(done, color: theme.isNothing ? theme.red : theme.primary)
                        .lineLimit(1)
                    Text(theme.label(subtitle))
                        .font(theme.bodyFont(11, weight: .medium))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.onSurfaceVariant)
                }
                Spacer()
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Quote / idea of the day (deterministic, refresh cycles)

    private static let quotes: [(text: String, tag: String)] = [
        ("Сделай одну маленькую вещь, но до конца.", "фокус"),
        ("Сначала телефон в сторону, потом гениальность.", "фокус"),
        ("25 минут тишины стоят часа суеты.", "фокус"),
        ("Идея без записи — это просто настроение.", "идея"),
        ("Запиши мысль сейчас, разберись потом.", "идея"),
        ("Лучший интерфейс — тот, что не мешает.", "дизайн"),
        ("Форма следует за настроением.", "дизайн"),
        ("Тёмная тема — это тоже характер.", "дизайн"),
        ("Привычка — это автопилот, который ты сам написал.", "привычки"),
        ("Серия из одного дня уже серия.", "привычки"),
        ("Вода, движение, сон. База не обсуждается.", "тело"),
        ("Прогулка — это отладка для головы.", "тело"),
        ("Не чини то, что не сломано. Улучшай то, что скучно.", "код"),
        ("Сначала работающая версия, потом красивая.", "код"),
        ("Баг найден — половина фикса готова.", "код"),
        ("Отдохнуть — тоже задача. Поставь галочку.", "отдых"),
        ("Пауза между сессиями — часть сессии.", "отдых"),
        ("Сегодня достаточно быть на 1% лучше.", "рост"),
        ("Сравнивай себя только со вчерашним собой.", "рост"),
        ("Большая цель делится на маленькие дела.", "рост"),
        ("Тишина — тоже звук, просто честный.", "настроение"),
        ("Красная точка на чёрном — уже стиль.", "настроение"),
        ("Точки складываются в цифры, дни — в серию.", "настроение"),
        ("Сделай красиво. Потом сделай ещё красивее.", "дизайн"),
    ]

    private var currentQuote: (text: String, tag: String) {
        let cal = Calendar.current
        let daySeed = cal.ordinality(of: .day, in: .year, for: Date()) ?? 1
        let idx = ((daySeed + quoteOffset) % Self.quotes.count
                   + Self.quotes.count) % Self.quotes.count
        return Self.quotes[idx]
    }

    private var quoteCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isMaterial ? theme.tertiaryContainer : nil) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    if theme.isMaterial {
                        ShapeBadge(theme: theme, kind: .flower, icon: "lightbulb.fill",
                                   fill: theme.tertiary, fg: theme.onTertiary, size: 44)
                    } else {
                        Circle().fill(theme.red).frame(width: 8, height: 8)
                    }
                    Text(theme.label("Идея дня · \(currentQuote.tag)"))
                        .font(theme.bodyFont(theme.isNothing ? 12 : 15, weight: .bold))
                        .tracking(theme.isNothing ? 2 : 0)
                        .foregroundStyle(theme.isNothing ? theme.muted
                                         : theme.onTertiaryContainer)
                    Spacer()
                    CircleIconButton(theme: theme, icon: "arrow.clockwise",
                                     haptics: haptics) {
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            quoteOffset += 1
                            quoteCopied = false
                        }
                    }
                    CircleIconButton(theme: theme,
                                     icon: quoteCopied ? "checkmark" : "doc.on.doc",
                                     filled: quoteCopied,
                                     haptics: haptics) {
                        UIPasteboard.general.string = currentQuote.text
                        quoteCopied = true
                    }
                }
                Text(theme.isNothing ? currentQuote.text.uppercased() : currentQuote.text)
                    .font(theme.isNothing
                          ? .system(size: 16, weight: .semibold, design: .monospaced)
                          : .system(size: 21, weight: .bold, design: .rounded))
                    .tracking(theme.isNothing ? 1.2 : 0)
                    .foregroundStyle(theme.isNothing ? theme.text
                                     : theme.onTertiaryContainer)
                    .fixedSize(horizontal: false, vertical: true)
                MorphChip(theme: theme, title: "Записать в заметки",
                          icon: "square.and.pencil", selected: false,
                          haptics: haptics) {
                    selectedTab = 3
                }
            }
        }
    }

    // MARK: Mini month calendar

    private var calendarCard: some View {
        let cal = Calendar.current
        let now = Date()
        let monthStart = cal.date(from: cal.dateComponents([.year, .month], from: now)) ?? now
        let daysInMonth = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let firstWeekday = cal.component(.weekday, from: monthStart) // 1 = Sunday
        let leadingBlanks = (firstWeekday + 5) % 7 // Monday-first grid
        let today = cal.component(.day, from: now)
        let monthTitle: String = {
            let f = DateFormatter()
            f.locale = Locale(identifier: "ru_RU")
            f.dateFormat = "LLLL yyyy"
            return f.string(from: now).capitalized
        }()
        let cells: [Int?] = Array(repeating: nil, count: leadingBlanks)
            + (1...daysInMonth).map { Optional($0) }
        let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
        let weekdayNames = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

        return MorphCard(theme: theme,
                         fill: theme.isMaterial ? theme.surfaceContainer : nil) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionTitle(theme: theme, title: monthTitle, icon: "calendar")
                    MorphChip(theme: theme, title: "Сегодня", icon: "scope",
                              selected: selectedDay == nil || selectedDay == today,
                              haptics: haptics) {
                        selectedDay = nil
                    }
                }
                HStack(spacing: 4) {
                    ForEach(weekdayNames, id: \.self) { name in
                        Text(theme.label(name))
                            .font(theme.bodyFont(11, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.onSurfaceVariant)
                            .frame(maxWidth: .infinity)
                    }
                }
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(Array(cells.enumerated()), id: \.offset) { pair in
                        if let day = pair.element {
                            calendarCell(day: day, isToday: day == today,
                                         isSelected: (selectedDay ?? today) == day,
                                         monthStart: monthStart)
                        } else {
                            Color.clear.frame(height: 40)
                        }
                    }
                }
                HStack(spacing: 14) {
                    legendDot(color: theme.isNothing ? theme.red : theme.primary,
                              text: "привычки")
                    legendDot(color: theme.isNothing ? theme.text : theme.tertiary,
                              text: "дела")
                    Spacer()
                }
                Text(theme.label(calendarDetailText(day: selectedDay ?? today,
                                                    monthStart: monthStart,
                                                    isToday: (selectedDay ?? today) == today)))
                    .font(theme.bodyFont(12, weight: .medium))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(theme.label(text))
                .font(theme.bodyFont(11, weight: .medium))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.onSurfaceVariant)
        }
    }

    private func dateFor(day: Int, monthStart: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: day - 1, to: monthStart) ?? monthStart
    }

    private func calendarCell(day: Int, isToday: Bool, isSelected: Bool,
                              monthStart: Date) -> some View {
        let date = dateFor(day: day, monthStart: monthStart)
        let habitDone = store.habits.contains { $0.isDone(on: date) }
        let taskDone = store.tasks.contains { task in
            guard let done = task.completedDate else { return false }
            return Calendar.current.isDate(done, inSameDayAs: date)
        }
        let bg: Color
        let fg: Color
        if isToday {
            bg = theme.isNothing ? theme.red : theme.primary
            fg = theme.isNothing ? Color.white : theme.onPrimary
        } else if isSelected {
            bg = theme.isMaterial ? theme.primaryContainer : theme.surface2
            fg = theme.isMaterial ? theme.onPrimaryContainer : theme.text
        } else {
            bg = Color.clear
            fg = theme.text
        }
        return Button {
            morphHapticSelection(enabled: haptics)
            selectedDay = day
        } label: {
            VStack(spacing: 3) {
                Text("\(day)")
                    .font(theme.bodyFont(13, weight: isToday ? .heavy : .semibold))
                    .foregroundStyle(fg)
                HStack(spacing: 3) {
                    Circle()
                        .fill(habitDone
                              ? (isToday ? fg : (theme.isNothing ? theme.red : theme.primary))
                              : Color.clear)
                        .frame(width: 5, height: 5)
                    Circle()
                        .fill(taskDone
                              ? (isToday ? fg : (theme.isNothing ? theme.text : theme.tertiary))
                              : Color.clear)
                        .frame(width: 5, height: 5)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 40)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 10 : 14,
                                 style: .continuous)
                    .fill(bg)
            )
        }
        .buttonStyle(.plain)
    }

    private func calendarDetailText(day: Int, monthStart: Date, isToday: Bool) -> String {
        let date = dateFor(day: day, monthStart: monthStart)
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "d MMMM"
        let habitsCount = store.habits.filter { $0.isDone(on: date) }.count
        let tasksCount = store.tasks.filter { task in
            guard let done = task.completedDate else { return false }
            return Calendar.current.isDate(done, inSameDayAs: date)
        }.count
        let focusMin = store.focusHistory[Store.dayKey(date)] ?? 0
        let prefix = isToday ? "Сегодня" : f.string(from: date)
        return "\(prefix): привычек \(habitsCount), дел закрыто \(tasksCount), фокуса \(focusMin) мин."
    }

    // MARK: Week activity chart

    private var weekCard: some View {
        let week = store.weekFocus
        let maxMinutes = max(1, week.map { $0.minutes }.max() ?? 1)
        let total = week.reduce(0) { $0 + $1.minutes }
        let best = week.map { $0.minutes }.max() ?? 0
        let avg = week.isEmpty ? 0 : total / week.count
        return MorphCard(theme: theme,
                         fill: theme.isMaterial ? theme.surfaceContainerLow : nil) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Неделя активности",
                             icon: "chart.bar.fill")
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(week.enumerated()), id: \.offset) { pair in
                        let entry = pair.element
                        let isToday = pair.offset == week.count - 1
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
                                    .frame(height: 92)
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isToday
                                          ? (theme.isNothing ? theme.red : theme.primary)
                                          : (theme.isNothing ? theme.text.opacity(0.55)
                                             : theme.primary.opacity(0.45)))
                                    .frame(height: max(6, 92 * CGFloat(entry.minutes)
                                                       / CGFloat(maxMinutes)))
                            }
                            Text(theme.label(weekdayShort(dayKey: entry.day)))
                                .font(theme.bodyFont(11, weight: isToday ? .heavy : .semibold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(isToday ? theme.text : theme.muted)
                            // Tasks done that day as a small counter under the bar.
                            let tasksCount = tasksDone(onDayKey: entry.day)
                            HStack(spacing: 3) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 8, weight: .heavy))
                                Text("\(tasksCount)")
                                    .font(theme.bodyFont(10, weight: .bold))
                            }
                            .foregroundStyle(tasksCount > 0
                                ? (theme.isNothing ? theme.text : theme.tertiary)
                                : theme.onSurfaceVariant.opacity(0.6))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                HStack(spacing: 10) {
                    weekSummary(icon: "sum", text: "Всего \(total) мин")
                    weekSummary(icon: "chart.line.uptrend.xyaxis", text: "Среднее \(avg)")
                    weekSummary(icon: "trophy.fill", text: "Рекорд \(best)")
                }
                Text(theme.label("Столбцы — минуты фокуса, галочки — закрытые дела."))
                    .font(theme.bodyFont(11))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.onSurfaceVariant)
            }
        }
    }

    private func weekSummary(icon: String, text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
            Text(theme.label(text))
                .font(theme.bodyFont(11, weight: .bold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Capsule().fill(theme.isMaterial
                                   ? theme.secondaryContainer : theme.surface2))
    }

    private func tasksDone(onDayKey key: String) -> Int {
        store.tasks.filter { task in
            guard let done = task.completedDate else { return false }
            return Store.dayKey(done) == key
        }.count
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

    // MARK: Sunrise / sunset (Moscow, approximate) + moon phase

    private var sunCard: some View {
        let sun = Self.sunTimesMoscow(for: Date())
        let now = Date()
        let cal = Calendar.current
        let nowMinutes = Double(cal.component(.hour, from: now) * 60
                                + cal.component(.minute, from: now))
        let isDay = nowMinutes >= sun.sunrise && nowMinutes <= sun.sunset
        let dayLength = max(0, sun.sunset - sun.sunrise)
        let sunProgress = dayLength > 0
            ? min(1, max(0, (nowMinutes - sun.sunrise) / dayLength)) : 0
        let moon = Self.moonPhase(for: now)
        return MorphCard(theme: theme,
                         fill: theme.isMaterial ? theme.surfaceContainer : nil) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Солнце и луна", icon: "sun.max.fill")
                HStack(spacing: 12) {
                    sunStat(icon: "sunrise.fill", title: "Восход",
                            value: Self.minutesText(sun.sunrise),
                            kind: .arch,
                            fill: theme.isMaterial ? theme.primaryContainer : theme.surface2,
                            fg: theme.isMaterial ? theme.onPrimaryContainer : theme.text)
                    sunStat(icon: "sunset.fill", title: "Закат",
                            value: Self.minutesText(sun.sunset),
                            kind: .semicircle,
                            fill: theme.isMaterial ? theme.tertiaryContainer : theme.surface2,
                            fg: theme.isMaterial ? theme.onTertiaryContainer : theme.text)
                    sunStat(icon: "moon.fill", title: moon.name,
                            value: "\(moon.illumination)%",
                            kind: .cookie,
                            fill: theme.isMaterial ? theme.secondaryContainer : theme.surface2,
                            fg: theme.isMaterial ? theme.onSecondaryContainer : theme.text)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(theme.label(isDay ? "Сейчас день" : "Сейчас ночь"))
                            .font(theme.bodyFont(12, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                        Spacer()
                        Text(theme.label("Световой день \(Self.durationText(dayLength))"))
                            .font(theme.bodyFont(12, weight: .medium))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                    if theme.isNothing {
                        Capsule().fill(theme.faint).frame(height: 6)
                            .overlay(alignment: .leading) {
                                GeometryReader { geo in
                                    Capsule().fill(theme.red)
                                        .frame(width: geo.size.width
                                               * CGFloat(isDay ? sunProgress : 0))
                                }
                            }
                    } else {
                        WavyProgress(theme: theme,
                                     progress: isDay ? sunProgress : 0,
                                     color: theme.tertiary, height: 10)
                    }
                    Text(theme.label("Приблизительно для Москвы, без сети и геолокации."))
                        .font(theme.bodyFont(11))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.onSurfaceVariant)
                }
            }
        }
    }

    private func sunStat(icon: String, title: String, value: String,
                         kind: ExpressiveShapeKind, fill: Color, fg: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if theme.isMaterial {
                ShapeBadge(theme: theme, kind: kind, icon: icon,
                           fill: theme.surfaceContainerHighest, fg: fg, size: 40)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(icon == "sunset.fill" ? theme.red : theme.text)
            }
            if theme.isNothing {
                GeometryReader { geo in
                    FitDotText(text: value, maxWidth: geo.size.width, maxHeight: 26,
                               color: theme.text, dimColor: theme.faint)
                }
                .frame(height: 26)
            } else {
                Text(value)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(fg)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Text(theme.label(title))
                .font(theme.bodyFont(11, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22,
                                     style: .continuous).fill(fill))
    }

    private static func minutesText(_ minutes: Double) -> String {
        let total = Int(minutes.rounded())
        let wrapped = ((total % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", wrapped / 60, wrapped % 60)
    }

    private static func durationText(_ minutes: Double) -> String {
        let total = Int(minutes.rounded())
        return "\(total / 60) ч \(total % 60) мин"
    }

    /// Simplified solar approximation (NOAA-style), Moscow 55.7558N 37.6173E, UTC+3.
    /// Returns sunrise/sunset as minutes from local midnight. Approximate (±few min).
    private static func sunTimesMoscow(for date: Date) -> (sunrise: Double, sunset: Double) {
        let lat = 55.7558
        let lon = 37.6173
        let tzOffset = 3.0
        let cal = Calendar(identifier: .gregorian)
        let dayOfYear = Double(cal.ordinality(of: .day, in: .year, for: date) ?? 1)
        func compute(isSunrise: Bool) -> Double {
            let lngHour = lon / 15.0
            let t = dayOfYear + (((isSunrise ? 6.0 : 18.0) - lngHour) / 24.0)
            let meanAnomaly = (0.9856 * t) - 3.289
            var trueLong = meanAnomaly
                + (1.916 * sin(deg2rad(meanAnomaly)))
                + (0.020 * sin(deg2rad(2 * meanAnomaly)))
                + 282.634
            trueLong = normalize360(trueLong)
            var rightAsc = rad2deg(atan(0.91764 * tan(deg2rad(trueLong))))
            rightAsc = normalize360(rightAsc)
            rightAsc += (floor(trueLong / 90.0) * 90.0
                         - floor(rightAsc / 90.0) * 90.0)
            rightAsc /= 15.0
            let sinDec = 0.39782 * sin(deg2rad(trueLong))
            let cosDec = cos(asin(sinDec))
            let cosHour = (cos(deg2rad(90.833)) - (sinDec * sin(deg2rad(lat))))
                / (cosDec * cos(deg2rad(lat)))
            let clamped = min(1, max(-1, cosHour))
            var hourAngle = isSunrise ? 360.0 - rad2deg(acos(clamped))
                                      : rad2deg(acos(clamped))
            hourAngle /= 15.0
            let localMeanTime = hourAngle + rightAsc - (0.06571 * t) - 6.622
            var utc = localMeanTime - lngHour
            utc = utc.truncatingRemainder(dividingBy: 24)
            if utc < 0 { utc += 24 }
            var local = utc + tzOffset
            if local >= 24 { local -= 24 }
            return local * 60
        }
        return (compute(isSunrise: true), compute(isSunrise: false))
    }

    private static func deg2rad(_ d: Double) -> Double { d * Double.pi / 180 }
    private static func rad2deg(_ r: Double) -> Double { r * 180 / Double.pi }
    private static func normalize360(_ v: Double) -> Double {
        var r = v.truncatingRemainder(dividingBy: 360)
        if r < 0 { r += 360 }
        return r
    }

    /// Moon phase from synodic month, anchored at new moon 2000-01-06 18:14 UTC.
    private static func moonPhase(for date: Date) -> (name: String, illumination: Int) {
        let synodic = 29.530588853
        let anchor = Date(timeIntervalSince1970: 947182440) // 2000-01-06 18:14 UTC
        let days = date.timeIntervalSince(anchor) / 86400
        var age = days.truncatingRemainder(dividingBy: synodic)
        if age < 0 { age += synodic }
        let fraction = age / synodic
        let illumination = Int(((1 - cos(2 * Double.pi * fraction)) / 2 * 100).rounded())
        let name: String
        switch fraction {
        case ..<0.03, 0.97...: name = "Новолуние"
        case ..<0.22: name = "Растущий серп"
        case ..<0.28: name = "Первая четверть"
        case ..<0.47: name = "Растущая луна"
        case ..<0.53: name = "Полнолуние"
        case ..<0.72: name = "Убывающая луна"
        case ..<0.78: name = "Посл. четверть"
        default: name = "Убывающий серп"
        }
        return (name, illumination)
    }

    // MARK: New Year countdown

    private var countdownCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isMaterial ? theme.secondaryContainer : nil) {
            TimelineView(.periodic(from: Date(), by: 60)) { context in
                let now = context.date
                let cal = Calendar.current
                let year = cal.component(.year, from: now)
                let nextYear = cal.date(from: DateComponents(year: year + 1,
                                                             month: 1, day: 1)) ?? now
                let secondsLeft = max(0, nextYear.timeIntervalSince(now))
                let days = Int(secondsLeft) / 86400
                let hours = (Int(secondsLeft) % 86400) / 3600
                let minutes = (Int(secondsLeft) % 3600) / 60
                let yearStart = cal.date(from: DateComponents(year: year,
                                                              month: 1, day: 1)) ?? now
                let yearProgress = min(1, max(0, now.timeIntervalSince(yearStart)
                                              / max(1, nextYear.timeIntervalSince(yearStart))))
                let weekendText = daysToWeekendText(now)
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        if theme.isMaterial {
                            ShapeBadge(theme: theme, kind: .clover,
                                       icon: "party.popper.fill",
                                       fill: theme.secondary, fg: theme.onSecondary,
                                       size: 44)
                        } else {
                            Circle().fill(theme.red).frame(width: 8, height: 8)
                        }
                        Text(theme.label("До Нового года"))
                            .font(theme.bodyFont(theme.isNothing ? 12 : 16, weight: .bold))
                            .tracking(theme.isNothing ? 2 : 0)
                            .foregroundStyle(theme.isNothing ? theme.muted
                                             : theme.onSecondaryContainer)
                        Spacer()
                        Text("\(year + 1)")
                            .font(theme.bodyFont(13, weight: .heavy))
                            .foregroundStyle(theme.isNothing ? theme.red : theme.secondary)
                    }
                    if theme.isNothing {
                        GeometryReader { geo in
                            FitDotText(text: "\(days)D \(hours)H",
                                       maxWidth: geo.size.width, maxHeight: 52,
                                       color: theme.text, dimColor: theme.faint)
                        }
                        .frame(height: 52)
                        Text("ДНЕЙ \(days) · ЧАСОВ \(hours) · МИНУТ \(minutes)")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .tracking(1.6)
                            .foregroundStyle(theme.muted)
                    } else {
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            countdownUnit(value: "\(days)", unit: "дней")
                            countdownUnit(value: "\(hours)", unit: "часов")
                            countdownUnit(value: "\(minutes)", unit: "минут")
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(theme.label("\(year) год прошёл на \(Int(yearProgress * 100))%"))
                                .font(theme.bodyFont(12, weight: .bold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.isNothing ? theme.muted
                                                 : theme.onSecondaryContainer)
                            Spacer()
                            Text(theme.label(weekendText))
                                .font(theme.bodyFont(12, weight: .medium))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.isNothing ? theme.muted
                                                 : theme.onSecondaryContainer.opacity(0.75))
                        }
                        if theme.isNothing {
                            Capsule().fill(theme.faint).frame(height: 6)
                                .overlay(alignment: .leading) {
                                    GeometryReader { geo in
                                        Capsule().fill(theme.red)
                                            .frame(width: geo.size.width
                                                   * CGFloat(yearProgress))
                                    }
                                }
                        } else {
                            WavyProgress(theme: theme, progress: yearProgress,
                                         color: theme.secondary, height: 10)
                        }
                    }
                }
            }
        }
    }

    private func countdownUnit(value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .foregroundStyle(theme.onSecondaryContainer)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(unit)
                .font(theme.bodyFont(12, weight: .bold))
                .foregroundStyle(theme.onSecondaryContainer.opacity(0.7))
        }
    }

    private func daysToWeekendText(_ date: Date) -> String {
        let weekday = Calendar.current.component(.weekday, from: date) // 1 Sun ... 7 Sat
        switch weekday {
        case 7, 1: return "Сейчас выходные"
        case 6: return "Завтра выходные"
        default: return "До выходных: \(7 - weekday) дн."
        }
    }

    // MARK: Quick actions

    private var quickActions: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(theme: theme, title: "Быстрые действия", icon: "bolt.fill")
            let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
            LazyVGrid(columns: columns, spacing: 14) {
                quickTile(icon: "timer", title: "Фокус", kind: .cookie,
                          fill: theme.primaryContainer, fg: theme.onPrimaryContainer) {
                    selectedTab = 1
                }
                quickTile(icon: "plus.circle.fill", title: "Задача", kind: .clover,
                          fill: theme.secondaryContainer, fg: theme.onSecondaryContainer) {
                    selectedTab = 2
                }
                quickTile(icon: "square.and.pencil", title: "Заметка", kind: .flower,
                          fill: theme.tertiaryContainer, fg: theme.onTertiaryContainer) {
                    selectedTab = 3
                }
                quickTile(icon: "flask.fill", title: "Лаба", kind: .diamond,
                          fill: theme.primaryContainer, fg: theme.onPrimaryContainer) {
                    selectedTab = 4
                }
                quickTile(icon: "checklist", title: "Дела", kind: .squircle,
                          fill: theme.secondaryContainer, fg: theme.onSecondaryContainer) {
                    selectedTab = 2
                }
                quickTile(icon: "note.text", title: "Заметки", kind: .arch,
                          fill: theme.tertiaryContainer, fg: theme.onTertiaryContainer) {
                    selectedTab = 3
                }
                quickTile(icon: "wrench.and.screwdriver.fill", title: "Инструм.", kind: .bun,
                          fill: theme.primaryContainer, fg: theme.onPrimaryContainer) {
                    selectedTab = 5
                }
                quickTile(icon: "gearshape.fill", title: "Настройки", kind: .pill,
                          fill: theme.secondaryContainer, fg: theme.onSecondaryContainer) {
                    showSettings = true
                }
            }
            // Big shortcuts (kept from v1, richer containers).
            HStack(spacing: 12) {
                bigShortcut(icon: "timer", title: "Фокус",
                            subtitle: "Сессии, дыхание, звуки", tab: 1,
                            fill: theme.primaryContainer, fg: theme.onPrimaryContainer,
                            kind: .blob)
                bigShortcut(icon: "wrench.and.screwdriver.fill", title: "Инструменты",
                            subtitle: "Новые утилиты v2", tab: 5,
                            fill: theme.tertiaryContainer, fg: theme.onTertiaryContainer,
                            kind: .clover)
            }
        }
    }

    private func quickTile(icon: String, title: String, kind: ExpressiveShapeKind,
                           fill: Color, fg: Color,
                           action: @escaping () -> Void) -> some View {
        Button {
            morphHaptic(enabled: haptics)
            action()
        } label: {
            VStack(spacing: 7) {
                if theme.isMaterial {
                    ShapeBadge(theme: theme, kind: kind, icon: icon,
                               fill: fill, fg: fg, size: 56)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(theme.surface)
                            .overlay(RoundedRectangle(cornerRadius: 16,
                                                      style: .continuous)
                                        .stroke(theme.line, lineWidth: theme.isNothing ? 1 : 0))
                            .frame(width: 56, height: 56)
                        Image(systemName: icon)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(theme.text)
                        Circle().fill(theme.red).frame(width: 6, height: 6)
                            .offset(x: 20, y: -20)
                    }
                }
                Text(theme.label(title))
                    .font(theme.bodyFont(11, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    private func bigShortcut(icon: String, title: String, subtitle: String, tab: Int,
                             fill: Color, fg: Color,
                             kind: ExpressiveShapeKind) -> some View {
        Button {
            morphHaptic(enabled: haptics)
            selectedTab = tab
        } label: {
            MorphCard(theme: theme, radius: theme.isNothing ? 20 : 34,
                      fill: theme.isMaterial ? fill : nil, padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    if theme.isMaterial {
                        ShapeBadge(theme: theme, kind: kind, icon: icon,
                                   fill: theme.surfaceContainerHighest, fg: fg, size: 52)
                    } else {
                        HStack {
                            Image(systemName: icon)
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(theme.text)
                            Spacer()
                            Circle().fill(theme.red).frame(width: 7, height: 7)
                        }
                    }
                    Text(theme.label(title))
                        .font(theme.bodyFont(16, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.isNothing ? theme.text : fg)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(theme.label(subtitle))
                        .font(theme.bodyFont(12))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.isNothing ? theme.muted : fg.opacity(0.75))
                        .lineLimit(2)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Helpers

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
    private func secondsString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "ss"
        return f.string(from: date)
    }
}
