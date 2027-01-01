import SwiftUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

// MARK: - Settings v2.0.0
//
// Two design languages, one screen:
//  - Material 3 Expressive: tonal containers (surfaceContainer*), primary /
//    secondary / tertiary container palette, expressive shape badges.
//  - Nothing UI: black/white mono, dot-matrix ring, single red accent.
// Every control is wired to Prefs / Store; nothing here is decorative-only
// except the palette swatches and the about block, which are informational.

struct SettingsView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var resetTarget: ResetTarget? = nil
    @State private var showImporter: Bool = false
    @State private var dataMessage: String? = nil
    @State private var dataMessageIsError: Bool = false
    @State private var exportText: String = ""
    @State private var storageBytes: Int64 = 0
    @State private var notifStatus: UNAuthorizationStatus = .notDetermined
    @State private var notifMessage: String? = nil

    // MARK: Reset targets

    private enum ResetTarget: String, Identifiable {
        case tasks, habits, notes, focus, all
        var id: String { rawValue }
        var title: String {
            switch self {
            case .tasks: return "Сбросить задачи?"
            case .habits: return "Сбросить привычки?"
            case .notes: return "Сбросить заметки?"
            case .focus: return "Сбросить статистику фокуса?"
            case .all: return "Сбросить все данные?"
            }
        }
        var message: String {
            switch self {
            case .tasks: return "Все задачи будут удалены. Привычки, заметки и фокус останутся."
            case .habits: return "Все привычки и их серии будут удалены. Остальные данные останутся."
            case .notes: return "Все заметки будут удалены. Остальные данные останутся."
            case .focus: return "Минуты и сессии фокуса обнулятся. Задачи, привычки и заметки останутся."
            case .all: return "Задачи, привычки, заметки и статистика фокуса будут удалены. Настройки стиля останутся."
            }
        }
        var doneMessage: String {
            switch self {
            case .tasks: return "Задачи сброшены."
            case .habits: return "Привычки сброшены."
            case .notes: return "Заметки сброшены."
            case .focus: return "Статистика фокуса сброшена."
            case .all: return "Все данные сброшены."
            }
        }
    }

    // MARK: Theme helpers (Material tonal tokens vs Nothing mono/red)

    private var cardFill: Color {
        theme.isNothing ? theme.surface : theme.surfaceContainerLow
    }
    private var innerFill: Color {
        theme.isNothing ? theme.surface2 : theme.surfaceContainer
    }
    private var innerFillHigh: Color {
        theme.isNothing ? theme.surface2 : theme.surfaceContainerHigh
    }
    private var selectedFill: Color {
        theme.isNothing ? theme.surface2 : theme.primaryContainer
    }
    private var primaryText: Color {
        theme.isNothing ? theme.text : theme.onSurface
    }
    private var secondaryText: Color {
        theme.isNothing ? theme.muted : theme.onSurfaceVariant
    }
    private var strokeColor: Color {
        theme.isNothing ? theme.line : theme.outlineVariant
    }
    private var accentIconColor: Color {
        theme.isNothing ? theme.red : theme.primary
    }

    // MARK: Bindings with side effects

    /// Picking a preset accent turns the custom colour off, so the picker
    /// never looks selected while a custom colour is actually applied.
    private var accentBinding: Binding<AccentChoice> {
        Binding(
            get: { prefs.accent.wrappedValue },
            set: { newValue in
                prefs.accent.wrappedValue = newValue
                prefs.useCustomAccent.wrappedValue = false
            }
        )
    }

    /// ColorPicker speaks Color, prefs store hex. Choosing a colour in the
    /// picker enables the custom accent immediately.
    private var customColorBinding: Binding<Color> {
        Binding(
            get: { Color(morphHex: prefs.customAccentHex.wrappedValue) },
            set: { newColor in
                prefs.customAccentHex.wrappedValue = newColor.morphHexString
                prefs.useCustomAccent.wrappedValue = true
            }
        )
    }

    private var selectedShapeKind: ExpressiveShapeKind {
        SettingsView.shapeKind(for: prefs.shapeStyle.wrappedValue)
    }

    static func shapeKind(for value: Int) -> ExpressiveShapeKind {
        switch value {
        case 1: return .clover
        case 2: return .flower
        case 3: return .blob
        case 4: return .diamond
        default: return .cookie
        }
    }

    // MARK: Body

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        ScreenTitle(theme: theme, title: "Настройки",
                                    subtitle: "Стиль, формы, движение и данные")
                        CircleIconButton(theme: theme, icon: "xmark",
                                         haptics: prefs.haptics.wrappedValue) {
                            dismiss()
                        }
                    }

                    styleCard
                    if theme.isMaterial {
                        accentCard
                    }
                    appearanceCard
                    shapeAndMotionCard
                    dataCard
                    systemCard
                    aboutCard
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            refreshExport()
            refreshStorage()
            refreshNotificationStatus()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                refreshNotificationStatus()
            }
        }
        .fileImporter(isPresented: $showImporter,
                      allowedContentTypes: [.json, .text, .plainText],
                      allowsMultipleSelection: false) { result in
            handleImport(result)
        }
        .confirmationDialog(resetTarget?.title ?? "",
                            isPresented: Binding(
                                get: { resetTarget != nil },
                                set: { presented in
                                    if !presented { resetTarget = nil }
                                }
                            ),
                            titleVisibility: .visible) {
            if let target = resetTarget {
                Button(target == .all ? "Сбросить всё" : "Сбросить",
                       role: .destructive) {
                    performReset(target)
                }
            }
            Button("Отмена", role: .cancel) {
                resetTarget = nil
            }
        } message: {
            Text(resetTarget?.message ?? "")
        }
    }

    // MARK: - Design language

    private var styleCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, fill: cardFill) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Дизайн-язык", icon: "paintpalette.fill")
                StyleToggle(theme: theme, style: prefs.style,
                            haptics: prefs.haptics.wrappedValue)
                if theme.isMaterial {
                    Divider().background(strokeColor)
                    paletteRow
                    HStack(spacing: 8) {
                        Circle().fill(theme.seed).frame(width: 12, height: 12)
                            .overlay(Circle().stroke(strokeColor, lineWidth: theme.isNothing ? 1 : 0))
                        Text("Seed тональной палитры: \(theme.seed.morphHexString)")
                            .font(theme.bodyFont(12, weight: .semibold))
                            .foregroundStyle(secondaryText)
                    }
                } else {
                    HStack(spacing: 10) {
                        DotRing(progress: 0.72, dots: 24, color: theme.text,
                                dimColor: theme.faint, red: theme.red)
                            .frame(width: 34, height: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("В NOTHING UI АКЦЕНТ ВСЕГДА КРАСНЫЙ.")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .tracking(1.5)
                                .foregroundStyle(theme.muted)
                            Text("МОНОХРОМ, ТОЧЕЧНАЯ МАТРИЦА, НИЧЕГО ЛИШНЕГО.")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .tracking(1.5)
                                .foregroundStyle(theme.muted)
                        }
                    }
                }
            }
        }
    }

    /// Tonal palette preview: the actual M3 container tokens of this theme.
    private var paletteRow: some View {
        HStack(alignment: .top, spacing: 10) {
            paletteSwatch(name: "Primary", fill: theme.primary, fg: theme.onPrimary)
            paletteSwatch(name: "Primary cont.", fill: theme.primaryContainer,
                          fg: theme.onPrimaryContainer)
            paletteSwatch(name: "Secondary cont.", fill: theme.secondaryContainer,
                          fg: theme.onSecondaryContainer)
            paletteSwatch(name: "Tertiary cont.", fill: theme.tertiaryContainer,
                          fg: theme.onTertiaryContainer)
            paletteSwatch(name: "Surface high", fill: theme.surfaceContainerHigh,
                          fg: theme.onSurface)
        }
    }

    private func paletteSwatch(name: String, fill: Color, fg: Color) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(fill).frame(width: 42, height: 42)
                Circle().stroke(strokeColor, lineWidth: theme.isNothing ? 1 : 0).frame(width: 42, height: 42)
                Text("Aa")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(fg)
            }
            Text(name)
                .font(theme.bodyFont(9, weight: .semibold))
                .foregroundStyle(secondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Accent (Material only)

    private var accentCard: some View {
        MorphCard(theme: theme, fill: cardFill) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Цвет акцента", icon: "eyedropper.halffull")
                AccentPicker(theme: theme, accent: accentBinding,
                             haptics: prefs.haptics.wrappedValue)
                Divider().background(strokeColor)

                HStack(spacing: 12) {
                    ShapeBadge(theme: theme, kind: selectedShapeKind,
                               icon: "paintbrush.pointed.fill",
                               fill: prefs.useCustomAccent.wrappedValue
                                   ? Color(morphHex: prefs.customAccentHex.wrappedValue)
                                   : theme.surfaceContainerHighest,
                               fg: prefs.useCustomAccent.wrappedValue
                                   ? theme.onPrimary
                                   : theme.onSurfaceVariant,
                               size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Свой цвет")
                            .font(theme.bodyFont(16, weight: .semibold))
                            .foregroundStyle(primaryText)
                        Text(prefs.useCustomAccent.wrappedValue
                             ? "Включён: \(prefs.customAccentHex.wrappedValue)"
                             : "Выключен — работает пресет выше")
                            .font(theme.bodyFont(12))
                            .foregroundStyle(secondaryText)
                    }
                    Spacer()
                    MorphSwitch(theme: theme, isOn: prefs.useCustomAccent,
                                icon: "eyedropper.halffull")
                }

                HStack(spacing: 12) {
                    ColorPicker(selection: customColorBinding, supportsOpacity: false) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Выбрать свой цвет")
                                .font(theme.bodyFont(15, weight: .semibold))
                                .foregroundStyle(primaryText)
                            Text("Палитра пересоберётся из этого цвета")
                                .font(theme.bodyFont(12))
                                .foregroundStyle(secondaryText)
                        }
                    }
                    Text(prefs.customAccentHex.wrappedValue)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(innerFillHigh))
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22,
                                     style: .continuous)
                        .fill(innerFill)
                )
            }
        }
    }

    // MARK: - Appearance

    private var appearanceCard: some View {
        MorphCard(theme: theme, fill: cardFill) {
            VStack(alignment: .leading, spacing: 6) {
                SectionTitle(theme: theme, title: "Внешний вид", icon: "circle.lefthalf.filled")
                switchRow(icon: prefs.dark.wrappedValue ? "moon.fill" : "sun.max.fill",
                          title: theme.isNothing
                              ? (prefs.dark.wrappedValue ? "Чёрная тема" : "Белая тема")
                              : (prefs.dark.wrappedValue ? "Тёмная тема" : "Светлая тема"),
                          subtitle: theme.isNothing
                              ? "Выкл — белый вариант Nothing UI"
                              : "Выкл — светлый Material 3",
                          isOn: prefs.dark)
                Divider().background(strokeColor)
                switchRow(icon: "hand.tap.fill",
                          title: "Вибрация",
                          subtitle: "Отклик при нажатиях и завершении сессий",
                          isOn: prefs.haptics)
            }
        }
    }

    private func switchRow(icon: String, title: String, subtitle: String,
                           isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            if theme.isMaterial {
                ShapeBadge(theme: theme, kind: selectedShapeKind, icon: icon,
                           fill: theme.secondaryContainer,
                           fg: theme.onSecondaryContainer, size: 42)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(theme.text)
                    .frame(width: 30)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.label(title))
                    .font(theme.bodyFont(16, weight: .semibold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(primaryText)
                Text(theme.label(subtitle))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(secondaryText)
            }
            Spacer()
            MorphSwitch(theme: theme, isOn: isOn, icon: icon)
        }
        .padding(.vertical, 10)
        .onChange(of: isOn.wrappedValue) { _, _ in
            morphHapticSelection(enabled: prefs.haptics.wrappedValue)
        }
    }

    // MARK: - Shapes & motion

    private struct ShapeOption: Identifiable {
        let value: Int
        let title: String
        let icon: String
        var id: Int { value }
    }

    private var shapeOptions: [ShapeOption] {
        [
            ShapeOption(value: 0, title: "Печенька", icon: "sparkles"),
            ShapeOption(value: 1, title: "Клевер", icon: "leaf.fill"),
            ShapeOption(value: 2, title: "Цветок", icon: "sun.max.fill"),
            ShapeOption(value: 3, title: "Блоб", icon: "drop.fill"),
            ShapeOption(value: 4, title: "Ромб", icon: "diamond.fill"),
        ]
    }

    private var shapeAndMotionCard: some View {
        MorphCard(theme: theme, fill: cardFill) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Формы и движение", icon: "square.on.circle")

                Text(theme.label("Форма значков"))
                    .font(theme.bodyFont(14, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(primaryText)
                HStack(spacing: 8) {
                    ForEach(shapeOptions) { option in
                        shapeOptionButton(option)
                    }
                }
                Text(theme.label("Выбрано: \(shapeTitle(for: prefs.shapeStyle.wrappedValue)). Форма применяется к значкам и карточкам приложения."))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(secondaryText)

                Divider().background(strokeColor)

                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(theme.label("Скорость анимаций"))
                                .font(theme.bodyFont(14, weight: .bold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(primaryText)
                            Spacer()
                            Text(speedText)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(innerFillHigh))
                        }
                        MorphSlider(theme: theme, value: prefs.animSpeed,
                                    range: 0.5...2.0, step: 0.1)
                        HStack {
                            Text("0,5× медленнее")
                            Spacer()
                            Text("2,0× быстрее")
                        }
                        .font(theme.bodyFont(11, weight: .medium))
                        .foregroundStyle(secondaryText)
                    }
                    // Live preview: recreated on every speed step / shape
                    // change so the loading animation restarts at the new pace.
                    SpeedPreview(theme: theme,
                                 speed: prefs.animSpeed.wrappedValue,
                                 kind: selectedShapeKind)
                        .id(speedPreviewID)
                }
            }
        }
    }

    private func shapeTitle(for value: Int) -> String {
        for option in shapeOptions where option.value == value {
            return option.title
        }
        return "Печенька"
    }

    private var speedText: String {
        let raw = String(format: "%.1f", prefs.animSpeed.wrappedValue)
        return raw.replacingOccurrences(of: ".", with: ",") + "×"
    }

    private var speedPreviewID: String {
        let step = Int((prefs.animSpeed.wrappedValue * 10).rounded())
        return "\(step)-\(prefs.shapeStyle.wrappedValue)-\(theme.isNothing)"
    }

    private func shapeOptionButton(_ option: ShapeOption) -> some View {
        let selected = prefs.shapeStyle.wrappedValue == option.value
        return Button {
            morphHapticSelection(enabled: prefs.haptics.wrappedValue)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                prefs.shapeStyle.wrappedValue = option.value
            }
        } label: {
            VStack(spacing: 6) {
                ShapeBadge(theme: theme,
                           kind: SettingsView.shapeKind(for: option.value),
                           icon: selected ? "checkmark" : option.icon,
                           fill: selected
                               ? (theme.isNothing ? theme.red : theme.primary)
                               : innerFillHigh,
                           fg: selected
                               ? (theme.isNothing ? Color.white : theme.onPrimary)
                               : secondaryText,
                           size: 48)
                Text(theme.label(option.title))
                    .font(theme.bodyFont(11, weight: selected ? .bold : .medium))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(selected ? primaryText : secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22,
                                 style: .continuous)
                    .fill(selected ? selectedFill : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22,
                                 style: .continuous)
                    .stroke(selected ? accentIconColor : strokeColor,
                            lineWidth: theme.isNothing ? (selected ? 1.5 : 1) : 0)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Форма: \(option.title)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    // MARK: - Data

    private var dataCard: some View {
        MorphCard(theme: theme, fill: cardFill) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Данные", icon: "internaldrive.fill")

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12),
                                    GridItem(.flexible(), spacing: 12)],
                          spacing: 12) {
                    StatCard(theme: theme, icon: "checklist", title: "Задачи",
                             value: "\(store.tasks.count)", subtitle: "всего сохранено",
                             kind: .cookie)
                    StatCard(theme: theme, icon: "repeat", title: "Привычки",
                             value: "\(store.habits.count)", subtitle: "всего сохранено",
                             kind: .clover)
                    StatCard(theme: theme, icon: "note.text", title: "Заметки",
                             value: "\(store.notes.count)", subtitle: "всего сохранено",
                             kind: .flower)
                    StatCard(theme: theme, icon: "timer", title: "Фокус",
                             value: "\(store.focusMinutesTotal)", subtitle: "минут всего",
                             kind: .blob)
                }

                HStack(spacing: 8) {
                    Image(systemName: "internaldrive")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(accentIconColor)
                    Text(theme.label("Хранилище на устройстве: ≈ \(storageText). Всё хранится только локально, без аккаунтов."))
                        .font(theme.bodyFont(12))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(secondaryText)
                }

                if let message = dataMessage {
                    HStack(spacing: 8) {
                        Image(systemName: dataMessageIsError
                              ? "exclamationmark.triangle.fill"
                              : "checkmark.circle.fill")
                            .foregroundStyle(dataMessageIsError
                                             ? theme.danger
                                             : accentIconColor)
                        Text(theme.label(message))
                            .font(theme.bodyFont(13, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(primaryText)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20,
                                         style: .continuous)
                            .fill(dataMessageIsError
                                  ? theme.danger.opacity(0.14)
                                  : innerFill)
                    )
                }

                Divider().background(strokeColor)

                // Export
                ShareLink(item: exportText,
                          subject: Text("MORPH — экспорт данных"),
                          message: Text("Резервная копия задач, привычек, заметок и фокуса из MORPH.")) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 16, weight: .bold))
                        Text(theme.label("Экспорт JSON"))
                            .font(theme.bodyFont(16, weight: .bold))
                            .tracking(theme.labelTracking)
                    }
                    .foregroundStyle(theme.onAccent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28,
                                         style: .continuous)
                            .fill(theme.accent)
                    )
                }
                .simultaneousGesture(TapGesture().onEnded {
                    morphHaptic(enabled: prefs.haptics.wrappedValue)
                })

                HStack(spacing: 10) {
                    secondaryActionButton(icon: "doc.on.clipboard", title: "Копировать") {
                        copyExport()
                    }
                    secondaryActionButton(icon: "square.and.arrow.down", title: "Импорт файла") {
                        showImporter = true
                    }
                    secondaryActionButton(icon: "clipboard", title: "Из буфера") {
                        importFromPasteboard()
                    }
                }
                Text(theme.label("Импорт заменяет текущие данные содержимым файла MORPH JSON."))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(secondaryText)

                Divider().background(strokeColor)

                Text(theme.label("Сброс по разделам"))
                    .font(theme.bodyFont(14, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(primaryText)
                VStack(spacing: 8) {
                    resetRow(target: .tasks, icon: "checklist", title: "Задачи",
                             count: store.tasks.count, unit: "шт.")
                    resetRow(target: .habits, icon: "repeat", title: "Привычки",
                             count: store.habits.count, unit: "шт.")
                    resetRow(target: .notes, icon: "note.text", title: "Заметки",
                             count: store.notes.count, unit: "шт.")
                    resetRow(target: .focus, icon: "timer", title: "Фокус",
                             count: store.focusMinutesTotal, unit: "мин")
                }

                PrimaryButton(theme: theme, title: "Сбросить все данные", icon: "trash",
                              filled: false, haptics: prefs.haptics.wrappedValue) {
                    resetTarget = .all
                }
            }
        }
    }

    private func secondaryActionButton(icon: String, title: String,
                                       action: @escaping () -> Void) -> some View {
        Button {
            morphHaptic(enabled: prefs.haptics.wrappedValue)
            action()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 14, weight: .bold))
                Text(theme.label(title))
                    .font(theme.bodyFont(13, weight: .bold))
                    .tracking(theme.labelTracking)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(primaryText)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24,
                                 style: .continuous)
                    .fill(innerFillHigh)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24,
                                 style: .continuous)
                    .stroke(strokeColor, lineWidth: theme.isNothing ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
    }

    private func resetRow(target: ResetTarget, icon: String, title: String,
                          count: Int, unit: String) -> some View {
        HStack(spacing: 12) {
            if theme.isMaterial {
                ShapeBadge(theme: theme, kind: selectedShapeKind, icon: icon,
                           fill: theme.tertiaryContainer,
                           fg: theme.onTertiaryContainer, size: 40)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(theme.text)
                    .frame(width: 30)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.label(title))
                    .font(theme.bodyFont(15, weight: .semibold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(primaryText)
                Text(theme.label("Сейчас: \(count) \(unit)"))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(secondaryText)
            }
            Spacer()
            Button {
                morphHaptic(enabled: prefs.haptics.wrappedValue)
                resetTarget = target
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 12, weight: .bold))
                    Text(theme.label("Сбросить"))
                        .font(theme.bodyFont(13, weight: .bold))
                        .tracking(theme.labelTracking)
                }
                .foregroundStyle(theme.danger)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(Capsule().fill(theme.danger.opacity(0.12)))
                .overlay(Capsule().stroke(theme.danger.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(count == 0)
            .opacity(count == 0 ? 0.4 : 1)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22,
                             style: .continuous)
                .fill(innerFill)
        )
    }

    // MARK: Data actions

    private func refreshExport() {
        exportText = store.exportJSON()
    }

    private func copyExport() {
        if exportText.isEmpty { refreshExport() }
        UIPasteboard.general.string = exportText
        setDataMessage("JSON скопирован в буфер обмена.", isError: false)
        morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
    }

    private func importFromPasteboard() {
        guard let text = UIPasteboard.general.string,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            setDataMessage("В буфере обмена нет текста для импорта.", isError: true)
            morphHaptic(enabled: prefs.haptics.wrappedValue, style: .heavy)
            return
        }
        performImport(text)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure:
            setDataMessage("Не удалось открыть файл импорта.", isError: true)
            morphHaptic(enabled: prefs.haptics.wrappedValue, style: .heavy)
        case .success(let urls):
            guard let url = urls.first else {
                setDataMessage("Файл для импорта не выбран.", isError: true)
                return
            }
            let accessing = url.startAccessingSecurityScopedResource()
            defer {
                if accessing { url.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: url)
                guard let text = String(data: data, encoding: .utf8) else {
                    setDataMessage("Файл не в кодировке UTF-8, импорт отменён.", isError: true)
                    morphHaptic(enabled: prefs.haptics.wrappedValue, style: .heavy)
                    return
                }
                performImport(text)
            } catch {
                setDataMessage("Не удалось прочитать файл импорта.", isError: true)
                morphHaptic(enabled: prefs.haptics.wrappedValue, style: .heavy)
            }
        }
    }

    private func performImport(_ text: String) {
        if store.importJSON(text) {
            setDataMessage("Данные импортированы.", isError: false)
            morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
            refreshExport()
            refreshStorage()
        } else {
            setDataMessage("Импорт не удался: это не похоже на экспорт MORPH JSON. Текущие данные не изменены.",
                           isError: true)
            morphHaptic(enabled: prefs.haptics.wrappedValue, style: .heavy)
        }
    }

    private func performReset(_ target: ResetTarget) {
        if target == .all {
            store.resetAll()
        } else {
            store.resetSection(target.rawValue)
        }
        resetTarget = nil
        setDataMessage(target.doneMessage, isError: false)
        morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
        refreshExport()
        refreshStorage()
    }

    private func setDataMessage(_ message: String, isError: Bool) {
        withAnimation(.easeInOut(duration: 0.2)) {
            dataMessage = message
            dataMessageIsError = isError
        }
    }

    // MARK: Storage estimate

    private var storageText: String {
        ByteCountFormatter.string(fromByteCount: storageBytes, countStyle: .file)
    }

    /// Sum of the app's own UserDefaults payloads (morph.* keys): raw Data
    /// lengths plus a small estimate for strings / numbers / collections.
    private func refreshStorage() {
        var total: Int64 = 0
        let all = UserDefaults.standard.dictionaryRepresentation()
        for (key, value) in all where key.hasPrefix("morph.") {
            if let data = value as? Data {
                total += Int64(data.count)
            } else if let string = value as? String {
                total += Int64(string.utf8.count)
            } else if value is NSNumber {
                total += 8
            } else if JSONSerialization.isValidJSONObject(value),
                      let data = try? JSONSerialization.data(withJSONObject: value) {
                total += Int64(data.count)
            }
        }
        storageBytes = total
    }

    // MARK: - System (notifications)

    private var systemCard: some View {
        MorphCard(theme: theme, fill: cardFill) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Система", icon: "gearshape.fill")
                HStack(spacing: 12) {
                    if theme.isMaterial {
                        ShapeBadge(theme: theme, kind: selectedShapeKind,
                                   icon: notifIcon,
                                   fill: theme.secondaryContainer,
                                   fg: theme.onSecondaryContainer, size: 44)
                    } else {
                        Image(systemName: notifIcon)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(notifStatus == .denied ? theme.red : theme.text)
                            .frame(width: 32)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.label("Уведомления"))
                            .font(theme.bodyFont(16, weight: .semibold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(primaryText)
                        Text(theme.label(notifStatusText))
                            .font(theme.bodyFont(12))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(secondaryText)
                    }
                    Spacer()
                    Circle()
                        .fill(notifDotColor)
                        .frame(width: 10, height: 10)
                }
                Text(theme.label("Нужны, чтобы фокус-сессии и напоминания срабатывали, когда приложение свёрнуто."))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(secondaryText)
                if let message = notifMessage {
                    Text(theme.label(message))
                        .font(theme.bodyFont(13, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(primaryText)
                }
                PrimaryButton(theme: theme, title: notifButtonTitle,
                              icon: notifStatus == .notDetermined ? "bell.badge.fill" : "gearshape.fill",
                              filled: notifStatus == .notDetermined,
                              haptics: prefs.haptics.wrappedValue) {
                    handleNotificationButton()
                }
            }
        }
    }

    private var notifIcon: String {
        switch notifStatus {
        case .authorized, .provisional, .ephemeral:
            return "bell.fill"
        case .denied:
            return "bell.slash.fill"
        default:
            return "bell.badge.fill"
        }
    }

    private var notifDotColor: Color {
        switch notifStatus {
        case .authorized, .provisional, .ephemeral:
            return theme.isNothing ? theme.text : theme.primary
        case .denied:
            return theme.danger
        default:
            return secondaryText
        }
    }

    private var notifStatusText: String {
        switch notifStatus {
        case .authorized:
            return "Разрешены"
        case .provisional:
            return "Разрешены тихо, без баннеров"
        case .ephemeral:
            return "Разрешены временно"
        case .denied:
            return "Запрещены в настройках iOS"
        case .notDetermined:
            return "Ещё не запрашивались"
        @unknown default:
            return "Статус неизвестен"
        }
    }

    private var notifButtonTitle: String {
        switch notifStatus {
        case .notDetermined:
            return "Разрешить уведомления"
        case .denied:
            return "Открыть настройки iOS"
        default:
            return "Настройки уведомлений"
        }
    }

    private func refreshNotificationStatus() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                notifStatus = settings.authorizationStatus
            }
        }
    }

    private func handleNotificationButton() {
        if notifStatus == .notDetermined {
            UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    DispatchQueue.main.async {
                        notifMessage = granted
                            ? "Уведомления разрешены."
                            : "Уведомления не разрешены. Включить можно в настройках iOS."
                        refreshNotificationStatus()
                        if granted {
                            morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
                        }
                    }
                }
        } else if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }

    // MARK: - About

    private var aboutCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius, fill: cardFill) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    if theme.isNothing {
                        DotRing(progress: 0.72, dots: 28, color: theme.text,
                                dimColor: theme.faint, red: theme.red)
                            .frame(width: 54, height: 54)
                    } else {
                        ZStack {
                            BlobShape(phase: 0.7, wobble: 0.15)
                                .fill(
                                    LinearGradient(colors: [theme.primary, theme.tertiary],
                                                   startPoint: .topLeading,
                                                   endPoint: .bottomTrailing)
                                )
                                .frame(width: 56, height: 56)
                            Text("M")
                                .font(.system(size: 26, weight: .heavy, design: .rounded))
                                .foregroundStyle(theme.onPrimary)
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
                                .foregroundStyle(primaryText)
                        }
                        Text(theme.label("Версия 2.0.0"))
                            .font(theme.bodyFont(12, weight: .semibold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(secondaryText)
                    }
                    Spacer()
                    Text("2.0")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.isNothing ? Color.white : theme.onPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(theme.isNothing ? theme.red : theme.primary))
                }

                Text(theme.label("Приложение с двумя характерами. Работает полностью офлайн, без аккаунтов и ключей: фокус, задачи, привычки, заметки и лаборатория."))
                    .font(theme.bodyFont(13))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(secondaryText)

                designSystemRow(icon: "circle.hexagongrid.fill",
                                title: "Material 3 Expressive",
                                subtitle: "Тональная палитра из seed-цвета, выразительные формы, пружинные анимации",
                                active: theme.isMaterial)
                designSystemRow(icon: "circle.grid.3x3.fill",
                                title: "Nothing UI",
                                subtitle: "Точечная матрица, моноширинные подписи, чёрно-белый монохром и красный акцент",
                                active: theme.isNothing)
            }
        }
    }

    private func designSystemRow(icon: String, title: String, subtitle: String,
                                 active: Bool) -> some View {
        HStack(spacing: 12) {
            if theme.isMaterial {
                ShapeBadge(theme: theme, kind: selectedShapeKind, icon: icon,
                           fill: active ? theme.primaryContainer : theme.surfaceContainerHigh,
                           fg: active ? theme.onPrimaryContainer : theme.onSurfaceVariant,
                           size: 42)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(active ? theme.red : theme.muted)
                    .frame(width: 30)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(theme.label(title))
                        .font(theme.bodyFont(15, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(primaryText)
                    if active {
                        Text(theme.label("Сейчас активна"))
                            .font(theme.bodyFont(10, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.isNothing ? Color.white : theme.onPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(theme.isNothing ? theme.red : theme.primary))
                    }
                }
                Text(theme.label(subtitle))
                    .font(theme.bodyFont(12))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(secondaryText)
            }
            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22,
                             style: .continuous)
                .fill(active ? selectedFill : innerFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22,
                             style: .continuous)
                .stroke(active ? accentIconColor : strokeColor,
                        lineWidth: theme.isNothing ? (active ? 1.5 : 1) : 0)
        )
    }
}

// MARK: - Animation-speed live preview

/// ExpressiveLoading plus an orbiting shape badge whose rotation period is
/// driven directly by the speed setting, so the preview visibly speeds up /
/// slows down even if the loading indicator keeps its own internal pace.
/// The parent recreates this view (via .id) on every speed step, which
/// restarts both animations at the new pace.
private struct SpeedPreview: View {
    let theme: MorphTheme
    let speed: Double
    let kind: ExpressiveShapeKind
    @State private var spinning: Bool = false

    var body: some View {
        ZStack {
            ExpressiveLoading(theme: theme, size: 52)
            ZStack {
                ShapeBadge(theme: theme, kind: kind, icon: "bolt.fill",
                           fill: theme.isNothing ? theme.red : theme.tertiaryContainer,
                           fg: theme.isNothing ? Color.white : theme.onTertiaryContainer,
                           size: 26)
                    .offset(y: -42)
            }
            .frame(width: 92, height: 92)
            .rotationEffect(.degrees(spinning ? 360 : 0))
        }
        .frame(width: 92, height: 92)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26,
                             style: .continuous)
                .fill(theme.isNothing ? theme.surface2 : theme.surfaceContainer)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26,
                             style: .continuous)
                .stroke(theme.isNothing ? theme.line : theme.outlineVariant,
                        lineWidth: 1)
        )
        .onAppear {
            let safeSpeed = min(2.0, max(0.5, speed))
            withAnimation(.linear(duration: 2.4 / safeSpeed)
                .repeatForever(autoreverses: false)) {
                spinning = true
            }
        }
        .accessibilityLabel("Предпросмотр скорости анимаций")
    }
}
