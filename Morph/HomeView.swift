import SwiftUI

struct HomeView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @Binding var selectedTab: Int
    @EnvironmentObject private var store: Store
    @State private var showSettings = false

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Доброе утро"
        case 12..<18: return "Добрый день"
        case 18..<23: return "Добрый вечер"
        default: return "Доброй ночи"
        }
    }

    private var dateText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "EEEE, d MMMM"
        return f.string(from: Date()).capitalized
    }

    var body: some View {
        NavigationStack {
            ZStack {
                theme.bg.ignoresSafeArea()
                if theme.isMaterial {
                    decorativeBlobs
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        clockCard
                        styleHero
                        statsRow
                        shortcuts
                        Spacer(minLength: 12)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 24)
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showSettings) {
                SettingsView(theme: theme, prefs: prefs)
                    .environmentObject(store)
            }
        }
    }

    private var decorativeBlobs: some View {
        ZStack {
            BlobShape(phase: 0.8, wobble: 0.16)
                .fill(theme.accent.opacity(0.16))
                .frame(width: 300, height: 300)
                .offset(x: 150, y: -330)
            BlobShape(phase: 2.6, wobble: 0.18)
                .fill(theme.accent2.opacity(0.12))
                .frame(width: 240, height: 240)
                .offset(x: -170, y: 300)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                if theme.isNothing {
                    DotText(text: "MORPH", dot: 4.5, color: theme.text,
                            dimColor: theme.faint)
                } else {
                    Text("MORPH")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .tracking(4)
                        .foregroundStyle(theme.accent)
                }
                Text(theme.label(greeting))
                    .font(theme.titleFont(theme.isNothing ? 24 : 30))
                    .tracking(theme.isNothing ? 1.5 : 0)
                    .foregroundStyle(theme.text)
                Text(theme.label(dateText))
                    .font(theme.bodyFont(13, weight: .medium))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
            }
            Spacer()
            CircleIconButton(theme: theme, icon: "gearshape.fill",
                             haptics: prefs.haptics.wrappedValue) {
                showSettings = true
            }
        }
    }

    private var clockCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, padding: 22) {
            TimelineView(.periodic(from: Date(), by: 1)) { context in
                let now = context.date
                VStack(alignment: .leading, spacing: 8) {
                    if theme.isNothing {
                        GeometryReader { geo in
                            FitDotText(text: timeString(now, seconds: false),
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
                        }
                    } else {
                        Text(timeString(now, seconds: false))
                            .font(.system(size: 76, weight: .heavy, design: .rounded))
                            .foregroundStyle(
                                LinearGradient(colors: [theme.accent, theme.accent2],
                                               startPoint: .leading, endPoint: .trailing)
                            )
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("Секунды: \(secondsString(now))")
                            .font(theme.bodyFont(14, weight: .semibold))
                            .foregroundStyle(theme.muted)
                    }
                }
            }
        }
    }

    private var styleHero: some View {
        MorphCard(theme: theme, radius: theme.bigRadius) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Стиль интерфейса", icon: "wand.and.stars")
                Text(theme.isNothing
                     ? "МОНОХРОМ, ТОЧКИ И КРАСНЫЙ АКЦЕНТ. ОДНО НАЖАТИЕ — И ВСЁ ПРИЛОЖЕНИЕ ДРУГОЕ."
                     : "Одно нажатие — и всё приложение мгновенно меняет характер.")
                    .font(theme.bodyFont(13))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                StyleToggle(theme: theme, style: prefs.style,
                            haptics: prefs.haptics.wrappedValue)
                if theme.isMaterial {
                    Divider().background(theme.line)
                    Text("Цвет акцента")
                        .font(theme.bodyFont(14, weight: .bold))
                        .foregroundStyle(theme.text)
                    AccentPicker(theme: theme, accent: prefs.accent,
                                 haptics: prefs.haptics.wrappedValue)
                }
            }
        }
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            statCard(icon: "checkmark.circle.fill",
                     value: "\(store.tasksDoneToday)",
                     title: "Дел сегодня")
            statCard(icon: "timer",
                     value: "\(store.focusMinutesToday)",
                     title: "Минут фокуса")
            statCard(icon: "flame.fill",
                     value: "\(store.bestStreak)",
                     title: "Серия привычек")
        }
    }

    private func statCard(icon: String, value: String, title: String) -> some View {
        MorphCard(theme: theme, padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                if theme.isNothing {
                    Circle().fill(theme.red).frame(width: 7, height: 7)
                    GeometryReader { geo in
                        FitDotText(text: value, maxWidth: geo.size.width, maxHeight: 30,
                                   color: theme.text, dimColor: theme.faint)
                    }
                    .frame(height: 30)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(theme.accent)
                    Text(value)
                        .font(.system(size: 30, weight: .heavy, design: .rounded))
                        .foregroundStyle(theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Text(theme.label(title))
                    .font(theme.bodyFont(11, weight: .semibold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var shortcuts: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(theme: theme, title: "Быстрый старт", icon: "bolt.fill")
            HStack(spacing: 12) {
                shortcut(icon: "timer", title: "Фокус", subtitle: "Таймер и сессии", tab: 1)
                shortcut(icon: "checklist", title: "Дела", subtitle: "Задачи и привычки", tab: 2)
            }
            HStack(spacing: 12) {
                shortcut(icon: "note.text", title: "Заметки", subtitle: "Идеи и настроение", tab: 3)
                shortcut(icon: "flask.fill", title: "Лаборатория", subtitle: "Частицы и звук", tab: 4)
            }
        }
    }

    private func shortcut(icon: String, title: String, subtitle: String, tab: Int) -> some View {
        Button {
            morphHaptic(enabled: prefs.haptics.wrappedValue)
            selectedTab = tab
        } label: {
            MorphCard(theme: theme, radius: theme.isNothing ? 20 : 34, padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    if theme.isMaterial {
                        ZStack {
                            BlobShape(phase: Double(tab) * 1.1, wobble: 0.15)
                                .fill(theme.accent.opacity(0.20))
                                .frame(width: 52, height: 52)
                            Image(systemName: icon)
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(theme.accent)
                        }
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
                        .foregroundStyle(theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(theme.label(subtitle))
                        .font(theme.bodyFont(12))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.muted)
                        .lineLimit(2)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func timeString(_ date: Date, seconds: Bool) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = seconds ? "HH:mm:ss" : "HH:mm"
        return f.string(from: date)
    }
    private func secondsString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "ss"
        return f.string(from: date)
    }
}
