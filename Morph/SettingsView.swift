import SwiftUI

struct SettingsView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset: Bool = false
    @State private var didReset: Bool = false

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        ScreenTitle(theme: theme, title: "Настройки",
                                    subtitle: "Стиль, цвет и данные")
                        CircleIconButton(theme: theme, icon: "xmark",
                                         haptics: prefs.haptics.wrappedValue) {
                            dismiss()
                        }
                    }

                    styleCard
                    appearanceCard
                    dataCard
                    aboutCard
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .confirmationDialog("Сбросить все данные?",
                            isPresented: $confirmReset,
                            titleVisibility: .visible) {
            Button("Сбросить всё", role: .destructive) {
                store.resetAll()
                didReset = true
                morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Задачи, привычки, заметки и статистика фокуса будут удалены. Настройки стиля останутся.")
        }
    }

    private var styleCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Дизайн-язык", icon: "paintpalette.fill")
                StyleToggle(theme: theme, style: prefs.style,
                            haptics: prefs.haptics.wrappedValue)
                if theme.isMaterial {
                    Divider().background(theme.line)
                    Text("Цвет акцента")
                        .font(theme.bodyFont(14, weight: .bold))
                        .foregroundStyle(theme.text)
                    AccentPicker(theme: theme, accent: prefs.accent,
                                 haptics: prefs.haptics.wrappedValue)
                } else {
                    HStack(spacing: 8) {
                        Circle().fill(theme.red).frame(width: 8, height: 8)
                        Text("В NOTHING UI АКЦЕНТ ВСЕГДА КРАСНЫЙ.")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(theme.muted)
                    }
                }
            }
        }
    }

    private var appearanceCard: some View {
        MorphCard(theme: theme) {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(theme: theme, title: "Внешний вид", icon: "circle.lefthalf.filled")
                toggleRow(icon: "moon.fill",
                          title: theme.isNothing ? "Чёрная тема" : "Тёмная тема",
                          subtitle: theme.isNothing
                              ? "Выкл — белый вариант Nothing UI"
                              : "Выкл — светлый Material 3",
                          isOn: prefs.dark)
                Divider().background(theme.line)
                toggleRow(icon: "hand.tap.fill",
                          title: "Вибрация",
                          subtitle: "Отклик при нажатиях и завершении сессий",
                          isOn: prefs.haptics)
            }
        }
    }

    private func toggleRow(icon: String, title: String, subtitle: String,
                           isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(theme.isNothing ? theme.text : theme.accent)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.label(title))
                    .font(theme.bodyFont(16, weight: .semibold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                Text(theme.label(subtitle))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(theme.isNothing ? theme.red : theme.accent)
                .onChange(of: isOn.wrappedValue) { _, _ in
                    morphHapticSelection(enabled: prefs.haptics.wrappedValue)
                }
        }
        .padding(.vertical, 10)
    }

    private var dataCard: some View {
        MorphCard(theme: theme) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Данные", icon: "internaldrive.fill")
                Text(theme.label("Сейчас сохранено: задач — \(store.tasks.count), привычек — \(store.habits.count), заметок — \(store.notes.count). Всё хранится только на устройстве."))
                    .font(theme.bodyFont(13))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                if didReset {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(theme.isNothing ? theme.red : theme.accent)
                        Text(theme.label("Данные сброшены."))
                            .font(theme.bodyFont(14, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                    }
                }
                PrimaryButton(theme: theme, title: "Сбросить все данные", icon: "trash",
                              filled: false, haptics: prefs.haptics.wrappedValue) {
                    confirmReset = true
                }
            }
        }
    }

    private var aboutCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    if theme.isNothing {
                        DotRing(progress: 0.72, dots: 28, color: theme.text,
                                dimColor: theme.faint, red: theme.red)
                            .frame(width: 54, height: 54)
                    } else {
                        ZStack {
                            BlobShape(phase: 0.7, wobble: 0.15)
                                .fill(
                                    LinearGradient(colors: [theme.accent, theme.accent2],
                                                   startPoint: .topLeading,
                                                   endPoint: .bottomTrailing)
                                )
                                .frame(width: 56, height: 56)
                            Text("M")
                                .font(.system(size: 26, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.onAccent)
                        }
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        if theme.isNothing {
                            DotText(text: "MORPH", dot: 3.6, color: theme.text,
                                    dimColor: theme.faint)
                        } else {
                            Text("MORPH")
                                .font(.system(size: 20, weight: .heavy, design: .rounded))
                                .tracking(3)
                                .foregroundStyle(theme.text)
                        }
                        Text(theme.label("Версия 1.0.0"))
                            .font(theme.bodyFont(12, weight: .semibold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                }
                Text(theme.label("Приложение с двумя характерами: яркий Material 3 Expressive и строгий Nothing UI. Работает полностью офлайн, без аккаунтов и ключей."))
                    .font(theme.bodyFont(13))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
            }
        }
    }
}
