import SwiftUI
import Combine
import AVFoundation
import CoreImage
import CoreLocation
import CoreMotion
import UIKit

// MARK: - Tool catalogue

private enum ToolKind: String, CaseIterable, Identifiable {
    case calculator, converter, qr, flashlight, compass, level
    case random, password, worldClock, textCounter, morse, dateCalc
    case percent, bmi, roman, colorMixer, age, tip

    var id: String { rawValue }

    var title: String {
        switch self {
        case .calculator: return "Калькулятор"
        case .converter: return "Конвертер"
        case .qr: return "QR-код"
        case .flashlight: return "Фонарик"
        case .compass: return "Компас"
        case .level: return "Уровень"
        case .random: return "Случайность"
        case .password: return "Пароли"
        case .worldClock: return "Мировые часы"
        case .textCounter: return "Счётчик текста"
        case .morse: return "Азбука Морзе"
        case .dateCalc: return "Калькулятор дат"
        case .percent: return "Проценты"
        case .bmi: return "Индекс массы тела"
        case .roman: return "Римские цифры"
        case .colorMixer: return "Микшер цвета"
        case .age: return "Возраст"
        case .tip: return "Чаевые"
        }
    }
    var subtitle: String {
        switch self {
        case .calculator: return "С историей вычислений"
        case .converter: return "Длина, масса, данные…"
        case .qr: return "Текст и ссылки в код"
        case .flashlight: return "Вспышка камеры"
        case .compass: return "Азимут и стороны света"
        case .level: return "Пузырьковый уровень"
        case .random: return "Кубик, монета, числа"
        case .password: return "Надёжные пароли"
        case .worldClock: return "Время в 6 городах"
        case .textCounter: return "Символы, слова, чтение"
        case .morse: return "Текст, звук и вспышка"
        case .dateCalc: return "Дни между датами"
        case .percent: return "Три режима расчёта"
        case .bmi: return "Рост, вес, норма"
        case .roman: return "В обе стороны"
        case .colorMixer: return "RGB, HEX, дополнение"
        case .age: return "Точный возраст"
        case .tip: return "Счёт на компанию"
        }
    }
    var icon: String {
        switch self {
        case .calculator: return "plus.forwardslash.minus"
        case .converter: return "arrow.left.arrow.right"
        case .qr: return "qrcode"
        case .flashlight: return "flashlight.on.fill"
        case .compass: return "location.north.circle.fill"
        case .level: return "level"
        case .random: return "dice.fill"
        case .password: return "key.fill"
        case .worldClock: return "globe.europe.africa.fill"
        case .textCounter: return "textformat.size"
        case .morse: return "dot.radiowaves.left.and.right"
        case .dateCalc: return "calendar.badge.clock"
        case .percent: return "percent"
        case .bmi: return "figure.stand"
        case .roman: return "building.columns.fill"
        case .colorMixer: return "paintpalette.fill"
        case .age: return "birthday.cake.fill"
        case .tip: return "banknote.fill"
        }
    }
    var shape: ExpressiveShapeKind {
        switch self {
        case .calculator: return .squircle
        case .converter: return .pill
        case .qr: return .cookie
        case .flashlight: return .arch
        case .compass: return .flower
        case .level: return .semicircle
        case .random: return .blob
        case .password: return .diamond
        case .worldClock: return .clover
        case .textCounter: return .bun
        case .morse: return .pill
        case .dateCalc: return .arch
        case .percent: return .cookie
        case .bmi: return .flower
        case .roman: return .squircle
        case .colorMixer: return .blob
        case .age: return .clover
        case .tip: return .diamond
        }
    }
}

// MARK: - Tools screen

struct ToolsView: View {
    let theme: MorphTheme
    let prefs: Prefs

    @State private var openTool: ToolKind? = nil
    @State private var searchText: String = ""

    private var filteredTools: [ToolKind] {
        let query = searchText.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return ToolKind.allCases }
        return ToolKind.allCases.filter {
            $0.title.lowercased().contains(query) || $0.subtitle.lowercased().contains(query)
        }
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenTitle(theme: theme, title: "Инструменты",
                                subtitle: "18 утилит — все работают офлайн")
                    SearchPill(theme: theme, text: $searchText,
                               placeholder: "Найти инструмент")
                    if filteredTools.isEmpty {
                        EmptyState(theme: theme, icon: "magnifyingglass",
                                   title: "Ничего не нашлось",
                                   subtitle: "Попробуй другой запрос, например «компас».")
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                                  spacing: 12) {
                            ForEach(filteredTools) { tool in
                                toolCard(tool)
                            }
                        }
                    }
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .sheet(item: $openTool) { tool in
            ToolSheet(theme: theme, prefs: prefs, tool: tool)
        }
    }

    private func toolCard(_ tool: ToolKind) -> some View {
        Button {
            morphHaptic(enabled: prefs.haptics.wrappedValue, style: .light)
            openTool = tool
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                ShapeBadge(theme: theme, kind: tool.shape, icon: tool.icon,
                           fill: badgeFill(tool), fg: badgeForeground(tool), size: 52)
                Text(theme.label(tool.title))
                    .font(theme.bodyFont(16, weight: .heavy))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(tool.subtitle)
                    .font(theme.bodyFont(12))
                    .foregroundStyle(theme.muted)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .frame(minHeight: 150, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                    .fill(theme.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tool.title)
    }

    private func badgeFill(_ tool: ToolKind) -> Color {
        if theme.isNothing { return theme.surface2 }
        switch tool.shape {
        case .cookie, .flower, .blob: return theme.primaryContainer
        case .clover, .diamond, .bun: return theme.tertiaryContainer
        default: return theme.secondaryContainer
        }
    }
    private func badgeForeground(_ tool: ToolKind) -> Color {
        if theme.isNothing { return theme.text }
        switch tool.shape {
        case .cookie, .flower, .blob: return theme.onPrimaryContainer
        case .clover, .diamond, .bun: return theme.onTertiaryContainer
        default: return theme.onSecondaryContainer
        }
    }
}

// MARK: - Sheet shell + router

private struct ToolSheet: View {
    let theme: MorphTheme
    let prefs: Prefs
    let tool: ToolKind
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        ShapeBadge(theme: theme, kind: tool.shape, icon: tool.icon,
                                   fill: theme.primaryContainer,
                                   fg: theme.onPrimaryContainer, size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.label(tool.title))
                                .font(theme.titleFont(theme.isNothing ? 20 : 24))
                                .tracking(theme.isNothing ? 1.5 : 0)
                                .foregroundStyle(theme.text)
                            Text(tool.subtitle)
                                .font(theme.bodyFont(12))
                                .foregroundStyle(theme.muted)
                        }
                        Spacer()
                        CircleIconButton(theme: theme, icon: "xmark",
                                         haptics: prefs.haptics.wrappedValue) {
                            dismiss()
                        }
                    }
                    toolBody
                    Spacer(minLength: 16)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 24)
            }
        }
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder
    private var toolBody: some View {
        switch tool {
        case .calculator: CalculatorTool(theme: theme, prefs: prefs)
        case .converter: ConverterTool(theme: theme, prefs: prefs)
        case .qr: QRTool(theme: theme, prefs: prefs)
        case .flashlight: FlashlightTool(theme: theme, prefs: prefs)
        case .compass: CompassTool(theme: theme, prefs: prefs)
        case .level: LevelTool(theme: theme, prefs: prefs)
        case .random: RandomTool(theme: theme, prefs: prefs)
        case .password: PasswordTool(theme: theme, prefs: prefs)
        case .worldClock: WorldClockTool(theme: theme, prefs: prefs)
        case .textCounter: TextCounterTool(theme: theme, prefs: prefs)
        case .morse: MorseTool(theme: theme, prefs: prefs)
        case .dateCalc: DateCalcTool(theme: theme, prefs: prefs)
        case .percent: PercentTool(theme: theme, prefs: prefs)
        case .bmi: BMITool(theme: theme, prefs: prefs)
        case .roman: RomanTool(theme: theme, prefs: prefs)
        case .colorMixer: ColorMixerTool(theme: theme, prefs: prefs)
        case .age: AgeTool(theme: theme, prefs: prefs)
        case .tip: TipTool(theme: theme, prefs: prefs)
        }
    }
}

// MARK: - Shared tool helpers

private func toolParseNumber(_ text: String) -> Double? {
    let cleaned = text.replacingOccurrences(of: ",", with: ".")
        .replacingOccurrences(of: " ", with: "")
    guard !cleaned.isEmpty else { return nil }
    return Double(cleaned)
}

private func toolFormatNumber(_ value: Double) -> String {
    if !value.isFinite { return "—" }
    if value == value.rounded() && abs(value) < 1e15 {
        return String(format: "%.0f", value)
    }
    var text = String(format: "%.6f", value)
    while text.hasSuffix("0") { text.removeLast() }
    if text.hasSuffix(".") { text.removeLast() }
    return text.replacingOccurrences(of: ".", with: ",")
}

private func toolHex(_ color: Color) -> String {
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

private struct ToolCopyButton: View {
    let theme: MorphTheme
    let prefs: Prefs
    let text: String
    var title: String = "Копировать"
    @State private var copied: Bool = false

    var body: some View {
        MorphChip(theme: theme,
                  title: copied ? "Скопировано" : title,
                  icon: copied ? "checkmark" : "doc.on.doc",
                  selected: copied, haptics: prefs.haptics.wrappedValue) {
            UIPasteboard.general.string = text
            morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
            copied = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copied = false }
        }
    }
}

private struct ToolNumberField: View {
    let theme: MorphTheme
    let title: String
    @Binding var text: String
    var icon: String = "number"

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(theme.label(title))
                .font(theme.bodyFont(12, weight: .bold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(theme.isNothing ? theme.muted : theme.primary)
                TextField("0", text: $text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 20, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.text)
            }
            .padding(.horizontal, 14)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                    .fill(theme.surfaceContainerHigh)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
            )
        }
    }
}

private struct ToolResultCard: View {
    let theme: MorphTheme
    let title: String
    let value: String
    var icon: String = "equal.circle.fill"

    var body: some View {
        HStack(spacing: 12) {
            ShapeBadge(theme: theme, kind: .cookie, icon: icon,
                       fill: theme.primaryContainer,
                       fg: theme.onPrimaryContainer, size: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.label(title))
                    .font(theme.bodyFont(12, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                Text(value)
                    .font(theme.bodyFont(22, weight: .heavy))
                    .foregroundStyle(theme.text)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
            }
            Spacer()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                .fill(theme.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
        )
    }
}

private struct ToolShareItem: Identifiable {
    let id = UUID()
    let image: UIImage
}

private struct ToolActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

private func toolSliderRow(theme: MorphTheme, title: String, icon: String,
                           value: Binding<Double>,
                           range: ClosedRange<Double>,
                           step: Double = 1) -> some View {
    HStack(spacing: 12) {
        Image(systemName: icon)
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(theme.isNothing ? theme.text : theme.primary)
            .frame(width: 26)
        Text(theme.label(title))
            .font(theme.bodyFont(13, weight: .semibold))
            .tracking(theme.labelTracking)
            .foregroundStyle(theme.text)
            .frame(width: 128, alignment: .leading)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        MorphSlider(theme: theme, value: value, range: range, step: step)
    }
}

private func toolSwitchRow(theme: MorphTheme, title: String, icon: String,
                           isOn: Binding<Bool>) -> some View {
    HStack(spacing: 12) {
        MorphSwitch(theme: theme, isOn: isOn, icon: icon)
        Text(theme.label(title))
            .font(theme.bodyFont(14, weight: .semibold))
            .tracking(theme.labelTracking)
            .foregroundStyle(theme.text)
        Spacer()
    }
}

// MARK: - Calculator

private struct CalculatorTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var display: String = "0"
    @State private var accumulator: Double? = nil
    @State private var pendingOp: String? = nil
    @State private var freshEntry: Bool = true
    @State private var history: [String] = []

    private let rows: [[String]] = [
        ["C", "±", "%", "÷"],
        ["7", "8", "9", "×"],
        ["4", "5", "6", "−"],
        ["1", "2", "3", "+"],
        ["⌫", "0", ",", "="],
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .trailing, spacing: 4) {
                Text(pendingLine)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(theme.muted)
                    .lineLimit(1)
                Text(display)
                    .font(theme.isNothing
                          ? .system(size: 44, weight: .semibold, design: .monospaced)
                          : .system(size: 48, weight: .heavy, design: .rounded))
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .fill(theme.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
            )

            VStack(spacing: 10) {
                ForEach(0..<rows.count, id: \.self) { rowIndex in
                    HStack(spacing: 10) {
                        ForEach(rows[rowIndex], id: \.self) { key in
                            calcKey(key)
                        }
                    }
                }
            }

            HStack(spacing: 10) {
                ToolCopyButton(theme: theme, prefs: prefs, text: display,
                               title: "Копировать результат")
                Spacer()
            }

            if !history.isEmpty {
                HStack {
                    SectionTitle(theme: theme, title: "История", icon: "clock.arrow.circlepath")
                    MorphChip(theme: theme, title: "Очистить", icon: "trash",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        history.removeAll()
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(0..<history.count, id: \.self) { index in
                        Button {
                            let parts = history[index].components(separatedBy: " = ")
                            if let last = parts.last { display = last; freshEntry = true }
                        } label: {
                            HStack {
                                Text(history[index])
                                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(theme.text)
                                Spacer()
                                Image(systemName: "arrow.up.left.circle")
                                    .foregroundStyle(theme.muted)
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 18,
                                                 style: .continuous)
                                    .fill(theme.surfaceContainerHigh)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var pendingLine: String {
        guard let acc = accumulator, let op = pendingOp else { return " " }
        return "\(toolFormatNumber(acc)) \(op)"
    }

    private func calcKey(_ key: String) -> some View {
        let isOperator = ["÷", "×", "−", "+", "="].contains(key)
        let isUtility = ["C", "±", "%", "⌫"].contains(key)
        let isActiveOp = pendingOp == key && freshEntry
        return Button {
            morphHaptic(enabled: prefs.haptics.wrappedValue, style: .light)
            press(key)
        } label: {
            Group {
                if key == "⌫" {
                    Image(systemName: "delete.left.fill")
                        .font(.system(size: 20, weight: .bold))
                } else {
                    Text(key)
                        .font(theme.bodyFont(24, weight: .heavy))
                }
            }
            .foregroundStyle(keyForeground(isOperator: isOperator, isUtility: isUtility,
                                           isActiveOp: isActiveOp, key: key))
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                    .fill(keyFill(isOperator: isOperator, isUtility: isUtility,
                                  isActiveOp: isActiveOp, key: key))
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 28, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: isOperator || isUtility ? 0 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(key == "⌫" ? "Стереть" : key)
    }

    private func keyFill(isOperator: Bool, isUtility: Bool, isActiveOp: Bool, key: String) -> Color {
        if key == "=" { return theme.isNothing ? theme.red : theme.primary }
        if isActiveOp { return theme.isNothing ? theme.text : theme.primary }
        if isOperator { return theme.isNothing ? theme.surface2 : theme.primaryContainer }
        if isUtility { return theme.isNothing ? theme.surface2 : theme.tertiaryContainer }
        return theme.surfaceContainerHigh
    }
    private func keyForeground(isOperator: Bool, isUtility: Bool, isActiveOp: Bool, key: String) -> Color {
        if key == "=" { return theme.isNothing ? Color.white : theme.onPrimary }
        if isActiveOp { return theme.isNothing ? theme.bg : theme.onPrimary }
        if isOperator { return theme.isNothing ? theme.text : theme.onPrimaryContainer }
        if isUtility { return theme.isNothing ? theme.muted : theme.onTertiaryContainer }
        return theme.text
    }

    private func press(_ key: String) {
        switch key {
        case "C":
            display = "0"; accumulator = nil; pendingOp = nil; freshEntry = true
        case "⌫":
            if freshEntry { return }
            if display.count > 1 {
                display.removeLast()
                if display == "-" || display.isEmpty { display = "0" }
            } else {
                display = "0"
            }
        case "±":
            if let value = toolParseNumber(display) {
                display = toolFormatNumber(-value)
            }
        case "%":
            if let value = toolParseNumber(display) {
                if let acc = accumulator, pendingOp == "+" || pendingOp == "−" {
                    display = toolFormatNumber(acc * value / 100)
                } else {
                    display = toolFormatNumber(value / 100)
                }
                freshEntry = true
            }
        case ",", ".":
            if freshEntry {
                display = "0,"
                freshEntry = false
            } else if !display.contains(",") {
                display += ","
            }
        case "+", "−", "×", "÷":
            applyPending()
            pendingOp = key
            freshEntry = true
        case "=":
            if let acc = accumulator, let op = pendingOp,
               let current = toolParseNumber(display) {
                let result = compute(acc, op, current)
                let line = "\(toolFormatNumber(acc)) \(op) \(toolFormatNumber(current)) = \(resultText(result))"
                history.insert(line, at: 0)
                if history.count > 12 { history.removeLast(history.count - 12) }
                display = resultText(result)
                accumulator = nil
                pendingOp = nil
                freshEntry = true
                morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
            }
        default: // digit
            if freshEntry || display == "0" {
                display = key
                freshEntry = false
            } else if display.count < 16 {
                display += key
            }
        }
    }

    private func applyPending() {
        guard let current = toolParseNumber(display) else { return }
        if let acc = accumulator, let op = pendingOp, !freshEntry {
            let result = compute(acc, op, current)
            accumulator = result
            display = resultText(result)
        } else {
            accumulator = current
        }
    }

    private func compute(_ lhs: Double, _ op: String, _ rhs: Double) -> Double {
        switch op {
        case "+": return lhs + rhs
        case "−": return lhs - rhs
        case "×": return lhs * rhs
        case "÷": return rhs == 0 ? Double.nan : lhs / rhs
        default: return rhs
        }
    }

    private func resultText(_ value: Double) -> String {
        if value.isNaN { return "Ошибка" }
        return toolFormatNumber(value)
    }
}

// MARK: - Unit converter

private struct ConverterTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var category: Int = 0
    @State private var fromIndex: Int = 0
    @State private var toIndex: Int = 1
    @State private var inputText: String = "1"

    private struct UnitDef {
        let name: String
        let factor: Double // to base unit
    }
    private let categories = ["Длина", "Масса", "Температура", "Данные", "Скорость"]
    private let units: [[UnitDef]] = [
        [UnitDef(name: "мм", factor: 0.001), UnitDef(name: "см", factor: 0.01),
         UnitDef(name: "м", factor: 1), UnitDef(name: "км", factor: 1000),
         UnitDef(name: "дюйм", factor: 0.0254), UnitDef(name: "фут", factor: 0.3048),
         UnitDef(name: "миля", factor: 1609.344)],
        [UnitDef(name: "мг", factor: 0.000001), UnitDef(name: "г", factor: 0.001),
         UnitDef(name: "кг", factor: 1), UnitDef(name: "т", factor: 1000),
         UnitDef(name: "унция", factor: 0.0283495), UnitDef(name: "фунт", factor: 0.453592)],
        [UnitDef(name: "°C", factor: 1), UnitDef(name: "°F", factor: 1),
         UnitDef(name: "K", factor: 1)],
        [UnitDef(name: "байт", factor: 1), UnitDef(name: "КБ", factor: 1024),
         UnitDef(name: "МБ", factor: 1024 * 1024), UnitDef(name: "ГБ", factor: 1024 * 1024 * 1024),
         UnitDef(name: "ТБ", factor: 1024 * 1024 * 1024 * 1024)],
        [UnitDef(name: "м/с", factor: 1), UnitDef(name: "км/ч", factor: 1.0 / 3.6),
         UnitDef(name: "миля/ч", factor: 0.44704), UnitDef(name: "узел", factor: 0.514444)],
    ]

    private var currentUnits: [UnitDef] {
        units[min(max(category, 0), units.count - 1)]
    }
    private var safeFrom: Int { min(max(fromIndex, 0), currentUnits.count - 1) }
    private var safeTo: Int { min(max(toIndex, 0), currentUnits.count - 1) }

    private var result: Double? {
        guard let value = toolParseNumber(inputText) else { return nil }
        if category == 2 {
            // через Цельсий
            let celsius: Double
            switch safeFrom {
            case 1: celsius = (value - 32) * 5 / 9
            case 2: celsius = value - 273.15
            default: celsius = value
            }
            switch safeTo {
            case 1: return celsius * 9 / 5 + 32
            case 2: return celsius + 273.15
            default: return celsius
            }
        }
        return value * currentUnits[safeFrom].factor / currentUnits[safeTo].factor
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                SegmentedControl(theme: theme, options: categories,
                                 selection: $category, haptics: prefs.haptics.wrappedValue)
                    .padding(.vertical, 2)
            }
            .onChange(of: category) { _, _ in
                fromIndex = 0
                toIndex = min(1, currentUnits.count - 1)
            }

            ToolNumberField(theme: theme, title: "Значение", text: $inputText,
                            icon: "number")

            HStack(spacing: 10) {
                unitMenu(title: "Из", selection: $fromIndex)
                Button {
                    morphHaptic(enabled: prefs.haptics.wrappedValue, style: .light)
                    let swap = fromIndex
                    fromIndex = toIndex
                    toIndex = swap
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(theme.onPrimaryContainer)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(theme.primaryContainer))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Поменять единицы местами")
                unitMenu(title: "В", selection: $toIndex)
            }

            ToolResultCard(theme: theme, title: "Результат",
                           value: result.map {
                               "\(toolFormatNumber($0)) \(currentUnits[safeTo].name)"
                           } ?? "Введи число",
                           icon: "arrow.left.arrow.right.circle.fill")

            if let value = result {
                HStack(spacing: 10) {
                    ToolCopyButton(theme: theme, prefs: prefs,
                                   text: "\(toolFormatNumber(value)) \(currentUnits[safeTo].name)")
                    Spacer()
                }
            }

            // Быстрые значения
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["1", "10", "100", "1000", "0,5"], id: \.self) { quick in
                        MorphChip(theme: theme, title: quick, icon: nil,
                                  selected: inputText == quick,
                                  haptics: prefs.haptics.wrappedValue) {
                            inputText = quick
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func unitMenu(title: String, selection: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(theme.label(title))
                .font(theme.bodyFont(12, weight: .bold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
            Menu {
                ForEach(0..<currentUnits.count, id: \.self) { index in
                    Button(currentUnits[index].name) { selection.wrappedValue = index }
                }
            } label: {
                HStack {
                    Text(currentUnits[min(max(selection.wrappedValue, 0),
                                          currentUnits.count - 1)].name)
                        .font(theme.bodyFont(17, weight: .heavy))
                        .foregroundStyle(theme.text)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.muted)
                }
                .padding(.horizontal, 14)
                .frame(height: 54)
                .background(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                        .fill(theme.surfaceContainerHigh)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                        .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                )
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - QR generator

private struct QRTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var qrText: String = "MORPH — Material 3 и Nothing UI в одном приложении"
    @State private var correctionIndex: Int = 1
    @State private var shareItem: ToolShareItem? = nil
    @State private var inverted: Bool = false

    private let correctionLevels = ["L", "M", "Q", "H"]

    private var qrImage: UIImage? {
        let trimmed = qrText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let data = trimmed.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue(correctionLevels[min(max(correctionIndex, 0), 3)],
                        forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 14, y: 14))
        let context = CIContext()
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(theme.label("Текст или ссылка"))
                    .font(theme.bodyFont(12, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                TextField("https://…", text: $qrText, axis: .vertical)
                    .lineLimit(2...4)
                    .font(theme.bodyFont(16))
                    .foregroundStyle(theme.text)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                            .fill(theme.surfaceContainerHigh)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                            .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                    )
            }

            HStack(spacing: 10) {
                Text(theme.label("Надёжность"))
                    .font(theme.bodyFont(13, weight: .semibold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                SegmentedControl(theme: theme, options: correctionLevels,
                                 selection: $correctionIndex,
                                 haptics: prefs.haptics.wrappedValue)
                Spacer()
            }
            toolSwitchRow(theme: theme, title: "Инверсия цветов", icon: "circle.lefthalf.filled",
                          isOn: $inverted)

            ZStack {
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .fill(inverted ? Color.black : Color.white)
                if let image = qrImage {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .colorInvertIf(inverted)
                        .padding(28)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "qrcode")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundStyle(theme.muted)
                        Text("Введи текст, чтобы получить код")
                            .font(theme.bodyFont(13))
                            .foregroundStyle(theme.muted)
                    }
                    .padding(28)
                }
            }
            .frame(height: 300)
            .overlay(
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
            )

            HStack(spacing: 10) {
                MorphChip(theme: theme, title: "Поделиться картинкой",
                          icon: "square.and.arrow.up", selected: false,
                          haptics: prefs.haptics.wrappedValue) {
                    if let image = qrImage {
                        shareItem = ToolShareItem(image: image)
                    }
                }
                MorphChip(theme: theme, title: "Вставить из буфера",
                          icon: "doc.on.clipboard", selected: false,
                          haptics: prefs.haptics.wrappedValue) {
                    if let pasted = UIPasteboard.general.string, !pasted.isEmpty {
                        qrText = pasted
                    }
                }
                Spacer()
            }
            Text("\(qrText.count) символов. Уровень H переживает даже логотип поверх кода.")
                .font(theme.bodyFont(12))
                .foregroundStyle(theme.muted)
        }
        .sheet(item: $shareItem) { item in
            ToolActivityView(items: [item.image])
        }
    }
}

private extension View {
    @ViewBuilder
    func colorInvertIf(_ condition: Bool) -> some View {
        if condition {
            self.colorInvert()
        } else {
            self
        }
    }
}

// MARK: - Flashlight

private struct FlashlightTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var isOn: Bool = false
    @State private var level: Double = 1.0
    @State private var errorText: String = ""
    @State private var strobeOn: Bool = false
    @State private var strobeTimer: Timer? = nil

    private var torchAvailable: Bool {
        guard let device = AVCaptureDevice.default(for: .video) else { return false }
        return device.hasTorch && device.isTorchAvailable
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !torchAvailable {
                EmptyState(theme: theme, icon: "flashlight.off.fill",
                           title: "Вспышка недоступна",
                           subtitle: "На этом устройстве нет фонарика или он занят другим приложением. Экранная подсветка ниже всё равно работает.")
                screenLight
            } else {
                Button {
                    morphHaptic(enabled: prefs.haptics.wrappedValue, style: .heavy)
                    setTorch(on: !isOn)
                } label: {
                    ZStack {
                        ExpressiveShape(kind: .flower)
                            .fill(isOn ? theme.primary : theme.surfaceContainerHigh)
                            .frame(width: 190, height: 190)
                        VStack(spacing: 8) {
                            Image(systemName: isOn ? "flashlight.on.fill" : "flashlight.off.fill")
                                .font(.system(size: 52, weight: .bold))
                                .foregroundStyle(isOn ? theme.onPrimary : theme.muted)
                            Text(theme.label(isOn ? "Включён" : "Выключен"))
                                .font(theme.bodyFont(15, weight: .heavy))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(isOn ? theme.onPrimary : theme.text)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isOn ? "Выключить фонарик" : "Включить фонарик")

                toolSliderRow(theme: theme,
                              title: "Яркость \(Int(level * 100))%",
                              icon: "sun.max.fill",
                              value: $level, range: 0.05...1.0, step: 0.05)
                    .onChange(of: level) { _, _ in
                        if isOn { setTorch(on: true) }
                    }

                toolSwitchRow(theme: theme, title: "Стробоскоп (SOS-режим)",
                              icon: "bolt.fill", isOn: $strobeOn)
                    .onChange(of: strobeOn) { _, newValue in
                        if newValue { startStrobe() } else { stopStrobe() }
                    }

                if !errorText.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(theme.errorColor)
                        Text(errorText)
                            .font(theme.bodyFont(13))
                            .foregroundStyle(theme.muted)
                    }
                }
                Text("Фонарик выключится сам, когда закроешь этот инструмент.")
                    .font(theme.bodyFont(12))
                    .foregroundStyle(theme.muted)
            }
        }
        .onDisappear {
            stopStrobe()
            if isOn { setTorch(on: false) }
        }
    }

    private var screenLight: some View {
        RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
            .fill(Color.white)
            .frame(height: 320)
            .overlay(
                VStack(spacing: 8) {
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.6))
                    Text("Экранная подсветка")
                        .font(theme.bodyFont(14, weight: .bold))
                        .foregroundStyle(Color.black.opacity(0.6))
                }
            )
    }

    private func setTorch(on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else {
            errorText = "Вспышка на этом устройстве недоступна."
            return
        }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            if on {
                try device.setTorchModeOn(level: Float(min(max(level, 0.05), 1.0)))
            } else {
                device.torchMode = .off
            }
            isOn = on
            errorText = ""
        } catch {
            errorText = "Не удалось управлять вспышкой. Возможно, она занята камерой."
            isOn = false
        }
    }

    private func startStrobe() {
        stopStrobe()
        var phase = false
        strobeTimer = Timer.scheduledTimer(withTimeInterval: 0.28, repeats: true) { _ in
            DispatchQueue.main.async {
                phase.toggle()
                setTorch(on: phase)
            }
        }
    }

    private func stopStrobe() {
        strobeTimer?.invalidate()
        strobeTimer = nil
    }
}

// MARK: - Compass

private final class CompassManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var heading: Double? = nil
    @Published var status: CLAuthorizationStatus = .notDetermined
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        status = manager.authorizationStatus
    }

    func start() {
        status = manager.authorizationStatus
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        if CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        }
    }

    func stop() {
        manager.stopUpdatingHeading()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.status = manager.authorizationStatus
            if self.status == .authorizedWhenInUse || self.status == .authorizedAlways {
                if CLLocationManager.headingAvailable() {
                    manager.startUpdatingHeading()
                }
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        DispatchQueue.main.async {
            let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
            if value >= 0 { self.heading = value }
        }
    }
}

private struct CompassTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @StateObject private var compass = CompassManager()

    private var directionName: String {
        guard let heading = compass.heading else { return "—" }
        let names = ["Север", "Северо-восток", "Восток", "Юго-восток",
                     "Юг", "Юго-запад", "Запад", "Северо-запад"]
        let index = Int((heading + 22.5) / 45) % 8
        return names[index]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if compass.status == .denied || compass.status == .restricted {
                EmptyState(theme: theme, icon: "location.slash.fill",
                           title: "Нет доступа к геопозиции",
                           subtitle: "Компасу нужно разрешение на геопозицию. Включи его в настройках iOS для MORPH.")
                PrimaryButton(theme: theme, title: "Открыть настройки",
                              icon: "gearshape.fill", haptics: prefs.haptics.wrappedValue) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            } else if !CLLocationManager.headingAvailable() {
                EmptyState(theme: theme, icon: "location.north.slash",
                           title: "Компас недоступен",
                           subtitle: "На этом устройстве нет датчика компаса.")
            } else {
                ZStack {
                    compassDial
                        .rotationEffect(.degrees(-(compass.heading ?? 0)))
                        .animation(.easeOut(duration: 0.25), value: compass.heading ?? 0)
                    VStack(spacing: 2) {
                        Image(systemName: "triangle.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(theme.red)
                        Spacer()
                    }
                    .padding(.top, 2)
                    VStack(spacing: 4) {
                        Text(compass.heading.map { "\(Int($0.rounded()))°" } ?? "—°")
                            .font(.system(size: 44, weight: .heavy, design: .monospaced))
                            .foregroundStyle(theme.text)
                        Text(theme.label(directionName))
                            .font(theme.bodyFont(15, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                }
                .frame(height: 320)
                .frame(maxWidth: .infinity)

                if compass.heading == nil {
                    HStack(spacing: 10) {
                        ExpressiveLoading(theme: theme, size: 28)
                        Text("Ищем север… покрути телефон восьмёркой для калибровки.")
                            .font(theme.bodyFont(13))
                            .foregroundStyle(theme.muted)
                    }
                } else {
                    Text("Держи телефон горизонтально, подальше от магнитов и металла.")
                        .font(theme.bodyFont(12))
                        .foregroundStyle(theme.muted)
                }
            }
        }
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
    }

    private var compassDial: some View {
        ZStack {
            Circle()
                .fill(theme.surfaceContainerLow)
                .frame(width: 300, height: 300)
            Circle()
                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                .frame(width: 300, height: 300)
            ForEach(0..<72, id: \.self) { tick in
                let isCardinal = tick % 18 == 0
                let isMajor = tick % 6 == 0
                Rectangle()
                    .fill(isCardinal ? theme.red : (isMajor ? theme.text : theme.faint))
                    .frame(width: isCardinal ? 3 : 2,
                           height: isCardinal ? 20 : (isMajor ? 13 : 7))
                    .offset(y: -136)
                    .rotationEffect(.degrees(Double(tick) * 5))
            }
            ForEach(0..<4, id: \.self) { index in
                let letters = ["С", "В", "Ю", "З"]
                Text(letters[index])
                    .font(theme.bodyFont(22, weight: .heavy))
                    .foregroundStyle(index == 0 ? theme.red : theme.text)
                    .offset(y: -104)
                    .rotationEffect(.degrees(Double(index) * 90))
            }
            ForEach(0..<4, id: \.self) { index in
                let letters = ["СВ", "ЮВ", "ЮЗ", "СЗ"]
                Text(letters[index])
                    .font(theme.bodyFont(13, weight: .bold))
                    .foregroundStyle(theme.muted)
                    .offset(y: -104)
                    .rotationEffect(.degrees(Double(index) * 90 + 45))
            }
        }
    }
}

// MARK: - Bubble level

private final class LevelManager: ObservableObject {
    @Published var pitchDegrees: Double = 0
    @Published var rollDegrees: Double = 0
    @Published var available: Bool = true
    private let motion = CMMotionManager()

    func start() {
        guard motion.isAccelerometerAvailable else {
            available = false
            return
        }
        available = true
        motion.accelerometerUpdateInterval = 1.0 / 30.0
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let acceleration = data?.acceleration else { return }
            // Телефон лежит экраном вверх: x/y — наклон, z — нормаль
            let pitch = atan2(acceleration.y,
                              sqrt(acceleration.x * acceleration.x
                                   + acceleration.z * acceleration.z)) * 180 / Double.pi
            let roll = atan2(-acceleration.x,
                             sqrt(acceleration.y * acceleration.y
                                  + acceleration.z * acceleration.z)) * 180 / Double.pi
            self.pitchDegrees = pitch
            self.rollDegrees = roll
        }
    }

    func stop() {
        motion.stopAccelerometerUpdates()
    }
}

private struct LevelTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @StateObject private var level = LevelManager()
    @State private var zeroPitch: Double = 0
    @State private var zeroRoll: Double = 0
    @State private var calibrated: Bool = false

    private var pitch: Double { level.pitchDegrees - zeroPitch }
    private var roll: Double { level.rollDegrees - zeroRoll }
    private var totalTilt: Double { sqrt(pitch * pitch + roll * roll) }
    private var isLevel: Bool { totalTilt < 0.6 }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !level.available {
                EmptyState(theme: theme, icon: "level",
                           title: "Акселерометр недоступен",
                           subtitle: "На этом устройстве нет датчика движения.")
            } else {
                ZStack {
                    Circle()
                        .fill(theme.surfaceContainerLow)
                        .frame(width: 280, height: 280)
                    Circle()
                        .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                        .frame(width: 280, height: 280)
                    Circle()
                        .stroke(isLevel ? (theme.isNothing ? theme.red : theme.text) : theme.outlineVariant,
                                lineWidth: isLevel ? 3 : 1)
                        .frame(width: 76, height: 76)
                    Circle()
                        .stroke(theme.faint, lineWidth: 1)
                        .frame(width: 170, height: 170)
                    Rectangle().fill(theme.faint).frame(width: 280, height: 1)
                    Rectangle().fill(theme.faint).frame(width: 1, height: 280)
                    Circle()
                        .fill(isLevel ? theme.primary : (theme.isNothing ? theme.red : theme.tertiary))
                        .frame(width: 54, height: 54)
                        .offset(x: bubbleOffset(roll), y: bubbleOffset(-pitch))
                        .animation(.easeOut(duration: 0.12), value: roll)
                        .animation(.easeOut(duration: 0.12), value: pitch)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 300)

                HStack(spacing: 10) {
                    StatCard(theme: theme, icon: "arrow.up.and.down",
                             title: "Наклон вперёд",
                             value: String(format: "%.1f°", pitch),
                             subtitle: "pitch", kind: .semicircle)
                    StatCard(theme: theme, icon: "arrow.left.and.right",
                             title: "Наклон вбок",
                             value: String(format: "%.1f°", roll),
                             subtitle: "roll", kind: .pill)
                    StatCard(theme: theme, icon: "level",
                             title: "Общий наклон",
                             value: String(format: "%.1f°", totalTilt),
                             subtitle: isLevel ? "Ровно!" : "Не ровно", kind: .cookie)
                }

                HStack(spacing: 10) {
                    MorphChip(theme: theme, title: "Калибровать ноль", icon: "scope",
                              selected: calibrated, haptics: prefs.haptics.wrappedValue) {
                        zeroPitch = level.pitchDegrees
                        zeroRoll = level.rollDegrees
                        calibrated = true
                        morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
                    }
                    MorphChip(theme: theme, title: "Сбросить", icon: "arrow.counterclockwise",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        zeroPitch = 0
                        zeroRoll = 0
                        calibrated = false
                    }
                    Spacer()
                }
                Text("Положи телефон на поверхность. Пузырёк в центре — поверхность ровная.")
                    .font(theme.bodyFont(12))
                    .foregroundStyle(theme.muted)
            }
        }
        .onAppear { level.start() }
        .onDisappear { level.stop() }
        .onChange(of: isLevel) { _, newValue in
            if newValue { morphHapticSuccess(enabled: prefs.haptics.wrappedValue) }
        }
    }

    private func bubbleOffset(_ degrees: Double) -> CGFloat {
        // 30° наклона = край круга
        CGFloat(min(max(degrees, -30), 30) / 30.0 * 105.0)
    }
}

// MARK: - Random: dice, coin, number

private struct RandomTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var mode: Int = 0 // Кубик / Монета / Число
    @State private var diceValues: [Int] = [6]
    @State private var diceCount: Double = 1
    @State private var coinResult: String = "?"
    @State private var coinFlips: Int = 0
    @State private var coinHeads: Int = 0
    @State private var rangeMin: Double = 1
    @State private var rangeMax: Double = 100
    @State private var numberResult: Int? = nil
    @State private var history: [String] = []
    @State private var rolling: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SegmentedControl(theme: theme, options: ["Кубик", "Монета", "Число"],
                             selection: $mode, haptics: prefs.haptics.wrappedValue)

            if mode == 0 {
                diceSection
            } else if mode == 1 {
                coinSection
            } else {
                numberSection
            }

            if !history.isEmpty {
                HStack {
                    SectionTitle(theme: theme, title: "История", icon: "clock.arrow.circlepath")
                    MorphChip(theme: theme, title: "Очистить", icon: "trash",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        history.removeAll()
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(0..<history.count, id: \.self) { index in
                        Text(history[index])
                            .font(theme.bodyFont(14, weight: .semibold))
                            .foregroundStyle(theme.text)
                            .padding(.horizontal, 14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 40)
                            .background(
                                RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 16,
                                                 style: .continuous)
                                    .fill(theme.surfaceContainerHigh)
                            )
                    }
                }
            }
        }
    }

    private var diceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ForEach(0..<diceValues.count, id: \.self) { index in
                    diceFace(diceValues[index])
                }
                Spacer()
                if diceValues.count > 1 {
                    VStack(spacing: 2) {
                        Text(theme.label("Сумма"))
                            .font(theme.bodyFont(11, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                        Text("\(diceValues.reduce(0, +))")
                            .font(theme.titleFont(30))
                            .foregroundStyle(theme.text)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)

            toolSliderRow(theme: theme, title: "Кубиков: \(Int(diceCount))",
                          icon: "dice.fill", value: $diceCount, range: 1...4, step: 1)
            PrimaryButton(theme: theme, title: rolling ? "Крутится…" : "Бросить кубик",
                          icon: "dice.fill", haptics: prefs.haptics.wrappedValue) {
                rollDice()
            }
        }
    }

    private func diceFace(_ value: Int) -> some View {
        // Позиции точек в сетке 3×3
        let pipMap: [Int: [Int]] = [
            1: [4], 2: [0, 8], 3: [0, 4, 8], 4: [0, 2, 6, 8],
            5: [0, 2, 4, 6, 8], 6: [0, 2, 3, 5, 6, 8],
        ]
        let pips = pipMap[value] ?? []
        return ZStack {
            RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 24, style: .continuous)
                .fill(theme.isNothing ? theme.surface2 : theme.primaryContainer)
                .frame(width: 92, height: 92)
            VStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(0..<3, id: \.self) { column in
                            Circle()
                                .fill(pips.contains(row * 3 + column)
                                      ? (theme.isNothing ? theme.text : theme.onPrimaryContainer)
                                      : Color.clear)
                                .frame(width: 16, height: 16)
                        }
                    }
                }
            }
        }
        .rotationEffect(.degrees(rolling ? 8 : 0))
        .accessibilityLabel("Кубик: \(value)")
    }

    private func rollDice() {
        rolling = true
        morphHaptic(enabled: prefs.haptics.wrappedValue, style: .heavy)
        for stepIndex in 0..<6 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(stepIndex) * 0.07) {
                diceValues = (0..<Int(diceCount)).map { _ in Int.random(in: 1...6) }
                if stepIndex == 5 {
                    rolling = false
                    let text = diceValues.count == 1
                        ? "Кубик: \(diceValues[0])"
                        : "Кубики: \(diceValues.map { String($0) }.joined(separator: " + ")) = \(diceValues.reduce(0, +))"
                    pushHistory(text)
                }
            }
        }
    }

    private var coinSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                ExpressiveShape(kind: .cookie)
                    .fill(coinResult == "Орёл" ? theme.primaryContainer : theme.tertiaryContainer)
                    .frame(width: 170, height: 170)
                VStack(spacing: 6) {
                    Image(systemName: coinResult == "?" ? "questionmark"
                          : (coinResult == "Орёл" ? "bird.fill" : "number"))
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(theme.isNothing ? theme.text : theme.onPrimaryContainer)
                    Text(theme.label(coinResult == "?" ? "Подбрось!" : coinResult))
                        .font(theme.bodyFont(18, weight: .heavy))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                }
            }
            .frame(maxWidth: .infinity)
            .rotation3DEffect(.degrees(rolling ? 360 : 0), axis: (x: 1, y: 0, z: 0))
            .animation(.easeInOut(duration: 0.5), value: rolling)

            if coinFlips > 0 {
                HStack(spacing: 10) {
                    StatCard(theme: theme, icon: "bird.fill", title: "Орлов",
                             value: "\(coinHeads)", subtitle: "из \(coinFlips)", kind: .cookie)
                    StatCard(theme: theme, icon: "number", title: "Решек",
                             value: "\(coinFlips - coinHeads)", subtitle: "из \(coinFlips)", kind: .flower)
                }
                WavyProgress(theme: theme,
                             progress: Double(coinHeads) / Double(max(coinFlips, 1)),
                             color: theme.primary, height: 14)
            }
            PrimaryButton(theme: theme, title: "Подбросить монету", icon: "arrow.up.circle.fill",
                          haptics: prefs.haptics.wrappedValue) {
                flipCoin()
            }
        }
    }

    private func flipCoin() {
        rolling = true
        morphHaptic(enabled: prefs.haptics.wrappedValue, style: .medium)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let heads = Bool.random()
            coinResult = heads ? "Орёл" : "Решка"
            coinFlips += 1
            if heads { coinHeads += 1 }
            rolling = false
            pushHistory("Монета: \(coinResult)")
        }
    }

    private var numberSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .fill(theme.surfaceContainerLow)
                    .frame(height: 130)
                Text(numberResult.map { String($0) } ?? "?")
                    .font(.system(size: 56, weight: .heavy, design: .monospaced))
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            toolSliderRow(theme: theme, title: "От: \(Int(rangeMin))", icon: "arrow.down.to.line",
                          value: $rangeMin, range: 0...999, step: 1)
            toolSliderRow(theme: theme, title: "До: \(Int(rangeMax))", icon: "arrow.up.to.line",
                          value: $rangeMax, range: 1...1000, step: 1)
            PrimaryButton(theme: theme, title: "Сгенерировать", icon: "sparkles",
                          haptics: prefs.haptics.wrappedValue) {
                let low = Int(min(rangeMin, rangeMax))
                let high = Int(max(rangeMin, rangeMax))
                numberResult = Int.random(in: low...high)
                if let value = numberResult {
                    pushHistory("Число \(low)…\(high): \(value)")
                }
            }
        }
    }

    private func pushHistory(_ text: String) {
        history.insert(text, at: 0)
        if history.count > 10 { history.removeLast(history.count - 10) }
    }
}

// MARK: - Password generator

private struct PasswordTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var length: Double = 16
    @State private var useUpper: Bool = true
    @State private var useLower: Bool = true
    @State private var useDigits: Bool = true
    @State private var useSymbols: Bool = true
    @State private var excludeAmbiguous: Bool = false
    @State private var password: String = ""
    @State private var showPassword: Bool = true

    private var charset: String {
        var result = ""
        if useLower { result += "abcdefghijkmnpqrstuvwxyz" + (excludeAmbiguous ? "" : "lo") }
        if useUpper { result += "ABCDEFGHJKLMNPQRSTUVWXYZ" + (excludeAmbiguous ? "" : "IO") }
        if useDigits { result += "23456789" + (excludeAmbiguous ? "" : "01") }
        if useSymbols { result += "!@#$%^&*()-_=+[]{}<>?" }
        return result
    }

    private var strength: (score: Double, label: String) {
        let classes = [useLower, useUpper, useDigits, useSymbols].filter { $0 }.count
        let score = min(1.0, (length / 24.0) * 0.6 + Double(classes) / 4.0 * 0.4)
        let label: String
        switch score {
        case ..<0.35: label = "Слабый"
        case ..<0.6: label = "Средний"
        case ..<0.85: label = "Надёжный"
        default: label = "Крепость"
        }
        return (score, label)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text(password.isEmpty ? "Нажми «Сгенерировать»"
                     : (showPassword ? password : String(repeating: "•", count: password.count)))
                    .font(.system(size: 19, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.text)
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                    .textSelection(.enabled)
                HStack(spacing: 10) {
                    WavyProgress(theme: theme, progress: strength.score,
                                 color: strength.score < 0.35 ? theme.errorColor : theme.primary,
                                 height: 12)
                    Text(theme.label(strength.label))
                        .font(theme.bodyFont(12, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .fill(theme.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
            )

            toolSliderRow(theme: theme, title: "Длина: \(Int(length))", icon: "ruler",
                          value: $length, range: 6...40, step: 1)
            toolSwitchRow(theme: theme, title: "Строчные буквы", icon: "textformat.size.smaller",
                          isOn: $useLower)
            toolSwitchRow(theme: theme, title: "Заглавные буквы", icon: "textformat.size.larger",
                          isOn: $useUpper)
            toolSwitchRow(theme: theme, title: "Цифры", icon: "number", isOn: $useDigits)
            toolSwitchRow(theme: theme, title: "Символы !@#$", icon: "asterisk", isOn: $useSymbols)
            toolSwitchRow(theme: theme, title: "Без похожих (0/O, 1/l)", icon: "eye.slash",
                          isOn: $excludeAmbiguous)
            toolSwitchRow(theme: theme, title: "Показывать пароль", icon: "eye",
                          isOn: $showPassword)

            HStack(spacing: 10) {
                PrimaryButton(theme: theme, title: "Сгенерировать", icon: "key.fill",
                              haptics: prefs.haptics.wrappedValue) {
                    generate()
                }
                if !password.isEmpty {
                    ToolCopyButton(theme: theme, prefs: prefs, text: password)
                }
            }
            Text("Пароль создаётся на устройстве и никуда не отправляется.")
                .font(theme.bodyFont(12))
                .foregroundStyle(theme.muted)
        }
        .onAppear { if password.isEmpty { generate() } }
    }

    private func generate() {
        let pool = Array(charset)
        guard !pool.isEmpty else {
            password = ""
            return
        }
        var result = ""
        for _ in 0..<Int(length) {
            if let char = pool.randomElement() { result.append(char) }
        }
        password = result
        morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
    }
}

// MARK: - World clock

private struct WorldClockTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var now: Date = Date()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private struct City {
        let name: String
        let zoneID: String
        let icon: String
    }
    private let cities: [City] = [
        City(name: "Москва", zoneID: "Europe/Moscow", icon: "building.2.fill"),
        City(name: "Санкт-Петербург", zoneID: "Europe/Moscow", icon: "building.columns.fill"),
        City(name: "Лондон", zoneID: "Europe/London", icon: "clock.fill"),
        City(name: "Нью-Йорк", zoneID: "America/New_York", icon: "building.2.crop.circle.fill"),
        City(name: "Дубай", zoneID: "Asia/Dubai", icon: "sun.max.fill"),
        City(name: "Токио", zoneID: "Asia/Tokyo", icon: "moon.stars.fill"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(0..<cities.count, id: \.self) { index in
                cityRow(cities[index])
            }
            Text("Время обновляется каждую секунду, часовые пояса берутся из системы.")
                .font(theme.bodyFont(12))
                .foregroundStyle(theme.muted)
        }
        .onReceive(ticker) { tickDate in now = tickDate }
    }

    private func cityRow(_ city: City) -> some View {
        let zone = TimeZone(identifier: city.zoneID) ?? TimeZone.current
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let hour = calendar.component(.hour, from: now)
        let isDay = hour >= 7 && hour < 21
        let offsetHours = Double(zone.secondsFromGMT(for: now)
                                 - TimeZone.current.secondsFromGMT(for: now)) / 3600.0
        let offsetText: String
        if offsetHours == 0 {
            offsetText = "как у тебя"
        } else if offsetHours > 0 {
            offsetText = "+\(toolFormatNumber(offsetHours)) ч от тебя"
        } else {
            offsetText = "\(toolFormatNumber(offsetHours)) ч от тебя"
        }
        return HStack(spacing: 12) {
            ShapeBadge(theme: theme, kind: .clover,
                       icon: isDay ? "sun.max.fill" : "moon.fill",
                       fill: isDay ? theme.primaryContainer : theme.tertiaryContainer,
                       fg: isDay ? theme.onPrimaryContainer : theme.onTertiaryContainer,
                       size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(theme.label(city.name))
                    .font(theme.bodyFont(16, weight: .heavy))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                    .lineLimit(1)
                Text("\(weekdayText(zone: zone)) · \(offsetText)")
                    .font(theme.bodyFont(12))
                    .foregroundStyle(theme.muted)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(timeText(zone: zone))
                    .font(.system(size: 24, weight: .heavy, design: .monospaced))
                    .foregroundStyle(theme.text)
                Text(secondsText(zone: zone))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundStyle(theme.muted)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                .fill(theme.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.cardRadius, style: .continuous)
                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
        )
    }

    private func timeText(zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.timeZone = zone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: now)
    }
    private func secondsText(zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.timeZone = zone
        formatter.dateFormat = ":ss · d MMM"
        return formatter.string(from: now)
    }
    private func weekdayText(zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.timeZone = zone
        formatter.dateFormat = "EEEE"
        return formatter.string(from: now).capitalized
    }
}

// MARK: - Text counter

private struct TextCounterTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var text: String = ""

    private var charCount: Int { text.count }
    private var charNoSpaces: Int { text.filter { !$0.isWhitespace }.count }
    private var wordCount: Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }
    private var sentenceCount: Int {
        text.filter { ".!?…".contains($0) }.count
    }
    private var paragraphCount: Int {
        text.components(separatedBy: "\n\n")
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
    }
    private var readingMinutes: Double { Double(wordCount) / 180.0 }
    private var longestWord: String {
        let words = text.split(whereSeparator: { $0.isWhitespace })
        return words.max(by: { $0.count < $1.count }).map { String($0) } ?? "—"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack(alignment: .topLeading) {
                TextEditor(text: $text)
                    .font(theme.bodyFont(16))
                    .foregroundStyle(theme.text)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .frame(height: 170)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22, style: .continuous)
                            .fill(theme.surfaceContainerHigh)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 22, style: .continuous)
                            .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                    )
                if text.isEmpty {
                    Text("Вставь или напиши текст…")
                        .font(theme.bodyFont(16))
                        .foregroundStyle(theme.muted)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 18)
                        .allowsHitTesting(false)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 10) {
                StatCard(theme: theme, icon: "character", title: "Символов",
                         value: "\(charCount)", subtitle: "всего", kind: .cookie)
                StatCard(theme: theme, icon: "textformat", title: "Без пробелов",
                         value: "\(charNoSpaces)", subtitle: "символов", kind: .flower)
                StatCard(theme: theme, icon: "text.word.spacing", title: "Слов",
                         value: "\(wordCount)", subtitle: "в тексте", kind: .clover)
                StatCard(theme: theme, icon: "text.quote", title: "Предложений",
                         value: "\(sentenceCount)", subtitle: "по знакам .!?", kind: .arch)
                StatCard(theme: theme, icon: "paragraph", title: "Абзацев",
                         value: "\(paragraphCount)", subtitle: "блоков", kind: .bun)
                StatCard(theme: theme, icon: "timer", title: "Чтение",
                         value: readingText, subtitle: "180 слов/мин", kind: .pill)
            }

            ToolResultCard(theme: theme, title: "Самое длинное слово",
                           value: longestWord, icon: "textformat.size.larger")

            HStack(spacing: 10) {
                MorphChip(theme: theme, title: "Вставить", icon: "doc.on.clipboard",
                          selected: false, haptics: prefs.haptics.wrappedValue) {
                    if let pasted = UIPasteboard.general.string { text = pasted }
                }
                if !text.isEmpty {
                    ToolCopyButton(theme: theme, prefs: prefs, text: text,
                                   title: "Копировать текст")
                    MorphChip(theme: theme, title: "Очистить", icon: "trash",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        text = ""
                    }
                }
                Spacer()
            }
        }
    }

    private var readingText: String {
        if wordCount == 0 { return "0 сек" }
        if readingMinutes < 1 {
            return "\(max(1, Int((readingMinutes * 60).rounded()))) сек"
        }
        return "\(toolFormatNumber((readingMinutes * 10).rounded() / 10)) мин"
    }
}

// MARK: - Morse translator

private final class MorseTonePlayer: ObservableObject {
    @Published var errorMessage: String? = nil
    @Published var isPlaying: Bool = false
    private let engine = AVAudioEngine()
    private var player: AVAudioPlayerNode? = nil
    private var started = false
    private let sampleRate = 44100.0

    func play(morse: String, flashTorch: Bool) {
        let unit = 0.11
        var timeline: [(on: Bool, duration: Double)] = []
        for char in morse {
            switch char {
            case ".":
                timeline.append((true, unit)); timeline.append((false, unit))
            case "-":
                timeline.append((true, unit * 3)); timeline.append((false, unit))
            case " ":
                timeline.append((false, unit * 2))
            case "/":
                timeline.append((false, unit * 4))
            default:
                break
            }
        }
        guard !timeline.isEmpty else { return }
        let totalDuration = timeline.reduce(0) { $0 + $1.duration }
        guard totalDuration < 60 else {
            errorMessage = "Слишком длинное сообщение для воспроизведения."
            return
        }
        guard let buffer = makeBuffer(timeline: timeline, totalDuration: totalDuration) else {
            return
        }
        if !started {
            guard setup() else { return }
        }
        guard let node = player else { return }
        node.stop()
        isPlaying = true
        node.scheduleBuffer(buffer, at: nil, options: []) { [weak self] in
            DispatchQueue.main.async { self?.isPlaying = false }
        }
        node.play()
        if flashTorch {
            scheduleTorchFlashes(timeline: timeline)
        }
    }

    private var flashGeneration = 0
    func stop() {
        flashGeneration += 1
        player?.stop()
        isPlaying = false
        setTorch(on: false)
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
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            errorMessage = "Не удалось создать аудиоформат."
            return false
        }
        let node = AVAudioPlayerNode()
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        player = node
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

    private func makeBuffer(timeline: [(on: Bool, duration: Double)],
                            totalDuration: Double) -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else {
            errorMessage = "Не удалось создать аудиоформат."
            return nil
        }
        let frames = AVAudioFrameCount(sampleRate * totalDuration)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channel = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frames
        var cursor = 0
        for segment in timeline {
            let segmentFrames = Int(sampleRate * segment.duration)
            for offset in 0..<segmentFrames {
                let index = cursor + offset
                guard index < Int(frames) else { break }
                if segment.on {
                    let t = Double(offset) / sampleRate
                    let fade = min(1.0, Double(offset) / 220.0,
                                   Double(segmentFrames - offset) / 220.0)
                    channel[index] = Float(0.45 * fade * sin(2 * Double.pi * 700 * t))
                } else {
                    channel[index] = 0
                }
            }
            cursor += segmentFrames
        }
        return buffer
    }

    private func scheduleTorchFlashes(timeline: [(on: Bool, duration: Double)]) {
        flashGeneration += 1
        let generation = flashGeneration
        var delay = 0.0
        for segment in timeline {
            let segmentDelay = delay
            let shouldBeOn = segment.on
            DispatchQueue.main.asyncAfter(deadline: .now() + segmentDelay) { [weak self] in
                guard let self = self, self.flashGeneration == generation else { return }
                self.setTorch(on: shouldBeOn)
            }
            delay += segment.duration
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self = self, self.flashGeneration == generation else { return }
            self.setTorch(on: false)
        }
    }

    private func setTorch(on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        } catch {
            // Вспышка необязательна: звук уже играет.
        }
    }
}

private struct MorseTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @StateObject private var tonePlayer = MorseTonePlayer()
    @State private var inputText: String = "SOS"
    @State private var flashTorch: Bool = false

    private static let table: [Character: String] = [
        "A": ".-", "B": "-...", "C": "-.-.", "D": "-..", "E": ".", "F": "..-.",
        "G": "--.", "H": "....", "I": "..", "J": ".---", "K": "-.-", "L": ".-..",
        "M": "--", "N": "-.", "O": "---", "P": ".--.", "Q": "--.-", "R": ".-.",
        "S": "...", "T": "-", "U": "..-", "V": "...-", "W": ".--", "X": "-..-",
        "Y": "-.--", "Z": "--..",
        "А": ".-", "Б": "-...", "В": ".--", "Г": "--.", "Д": "-..", "Е": ".",
        "Ё": ".", "Ж": "...-", "З": "--..", "И": "..", "Й": ".---", "К": "-.-",
        "Л": ".-..", "М": "--", "Н": "-.", "О": "---", "П": ".--.", "Р": ".-.",
        "С": "...", "Т": "-", "У": "..-", "Ф": "..-.", "Х": "....", "Ц": "-.-.",
        "Ч": "---.", "Ш": "----", "Щ": "--.-", "Ъ": "--.--", "Ы": "-.--",
        "Ь": "-..-", "Э": "..-..", "Ю": "..--", "Я": ".-.-",
        "1": ".----", "2": "..---", "3": "...--", "4": "....-", "5": ".....",
        "6": "-....", "7": "--...", "8": "---..", "9": "----.", "0": "-----",
        ".": ".-.-.-", ",": "--..--", "?": "..--..", "!": "-.-.--",
    ]

    private var isMorseInput: Bool {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        return trimmed.allSatisfy { ".-/ ".contains($0) }
    }

    private var outputText: String {
        if isMorseInput {
            let reverse: [String: Character] = Dictionary(
                MorseTool.table.map { ($0.value, $0.key) },
                uniquingKeysWith: { first, _ in first })
            let words = inputText.components(separatedBy: " / ")
            let decodedWords = words.map { word -> String in
                word.split(separator: " ").map { code in
                    reverse[String(code)].map { String($0) } ?? "�"
                }.joined()
            }
            return decodedWords.joined(separator: " ")
        }
        let words = inputText.uppercased().split(whereSeparator: { $0.isWhitespace })
        let encodedWords = words.map { word -> String in
            word.compactMap { MorseTool.table[$0] }.joined(separator: " ")
        }
        return encodedWords.filter { !$0.isEmpty }.joined(separator: " / ")
    }

    private var playableMorse: String {
        isMorseInput ? inputText : outputText
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(theme.label(isMorseInput ? "Морзе → текст" : "Текст → морзе"))
                    .font(theme.bodyFont(12, weight: .bold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
                TextField("SOS или ... --- ...", text: $inputText, axis: .vertical)
                    .lineLimit(2...4)
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                    .foregroundStyle(theme.text)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                            .fill(theme.surfaceContainerHigh)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                            .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                    )
            }

            ToolResultCard(theme: theme,
                           title: isMorseInput ? "Расшифровка" : "Код Морзе",
                           value: outputText.isEmpty ? "—" : outputText,
                           icon: "dot.radiowaves.left.and.right")

            toolSwitchRow(theme: theme, title: "Мигать вспышкой", icon: "flashlight.on.fill",
                          isOn: $flashTorch)

            HStack(spacing: 10) {
                PrimaryButton(theme: theme,
                              title: tonePlayer.isPlaying ? "Стоп" : "Прослушать",
                              icon: tonePlayer.isPlaying ? "stop.fill" : "play.fill",
                              haptics: prefs.haptics.wrappedValue) {
                    if tonePlayer.isPlaying {
                        tonePlayer.stop()
                    } else {
                        tonePlayer.play(morse: playableMorse, flashTorch: flashTorch)
                    }
                }
                if !outputText.isEmpty {
                    ToolCopyButton(theme: theme, prefs: prefs, text: outputText)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["SOS", "ПРИВЕТ", "MORPH", "... --- ..."], id: \.self) { sample in
                        MorphChip(theme: theme, title: sample, icon: nil,
                                  selected: inputText == sample,
                                  haptics: prefs.haptics.wrappedValue) {
                            inputText = sample
                        }
                    }
                }
                .padding(.vertical, 2)
            }

            if let message = tonePlayer.errorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "speaker.slash.fill")
                        .foregroundStyle(theme.errorColor)
                    Text(message)
                        .font(theme.bodyFont(12))
                        .foregroundStyle(theme.muted)
                }
            }
            Text("Поддерживаются русский и английский алфавиты, цифры. Слова в коде разделяются знаком /.")
                .font(theme.bodyFont(12))
                .foregroundStyle(theme.muted)
        }
        .onDisappear { tonePlayer.stop() }
    }
}

// MARK: - Date calculator

private struct DateCalcTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var mode: Int = 0 // Между датами / Прибавить дни
    @State private var firstDate: Date = Date()
    @State private var secondDate: Date = Calendar.current.date(
        byAdding: .day, value: 30, to: Date()) ?? Date()
    @State private var baseDate: Date = Date()
    @State private var addDays: Double = 30

    private var dayDifference: Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: min(firstDate, secondDate))
        let end = calendar.startOfDay(for: max(firstDate, secondDate))
        return calendar.dateComponents([.day], from: start, to: end).day ?? 0
    }
    private var components: DateComponents {
        Calendar.current.dateComponents([.year, .month, .day],
                                        from: min(firstDate, secondDate),
                                        to: max(firstDate, secondDate))
    }
    private var resultDate: Date {
        Calendar.current.date(byAdding: .day, value: Int(addDays), to: baseDate) ?? baseDate
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SegmentedControl(theme: theme, options: ["Между датами", "Прибавить дни"],
                             selection: $mode, haptics: prefs.haptics.wrappedValue)

            if mode == 0 {
                datePickerRow(title: "Первая дата", date: $firstDate)
                datePickerRow(title: "Вторая дата", date: $secondDate)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                    GridItem(.flexible())], spacing: 10) {
                    StatCard(theme: theme, icon: "calendar", title: "Дней",
                             value: "\(dayDifference)", subtitle: "разница", kind: .cookie)
                    StatCard(theme: theme, icon: "calendar.badge.clock", title: "Недель",
                             value: toolFormatNumber(Double(dayDifference) / 7),
                             subtitle: "примерно", kind: .arch)
                    StatCard(theme: theme, icon: "clock", title: "Часов",
                             value: "\(dayDifference * 24)", subtitle: "всего", kind: .pill)
                }
                ToolResultCard(theme: theme, title: "Точный интервал",
                               value: intervalText, icon: "calendar.badge.checkmark")
                HStack(spacing: 10) {
                    MorphChip(theme: theme, title: "До Нового года", icon: "party.popper.fill",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        firstDate = Date()
                        let calendar = Calendar.current
                        let year = calendar.component(.year, from: Date())
                        var parts = DateComponents()
                        parts.year = year + 1
                        parts.month = 1
                        parts.day = 1
                        secondDate = calendar.date(from: parts) ?? Date()
                    }
                    MorphChip(theme: theme, title: "Сегодня + 100 дней", icon: "calendar.badge.plus",
                              selected: false, haptics: prefs.haptics.wrappedValue) {
                        firstDate = Date()
                        secondDate = Calendar.current.date(byAdding: .day, value: 100,
                                                           to: Date()) ?? Date()
                    }
                    Spacer()
                }
            } else {
                datePickerRow(title: "Начальная дата", date: $baseDate)
                toolSliderRow(theme: theme, title: "Дней: \(Int(addDays))",
                              icon: "calendar.badge.plus",
                              value: $addDays, range: -365...730, step: 1)
                ToolResultCard(theme: theme, title: "Итоговая дата",
                               value: fullDateText(resultDate),
                               icon: "calendar.badge.checkmark")
                HStack(spacing: 10) {
                    ForEach([7, 14, 30, 90, 365], id: \.self) { preset in
                        MorphChip(theme: theme, title: "+\(preset)", icon: nil,
                                  selected: Int(addDays) == preset,
                                  haptics: prefs.haptics.wrappedValue) {
                            addDays = Double(preset)
                        }
                    }
                    Spacer()
                }
            }
        }
    }

    private var intervalText: String {
        let years = components.year ?? 0
        let months = components.month ?? 0
        let days = components.day ?? 0
        var parts: [String] = []
        if years > 0 { parts.append("\(years) г.") }
        if months > 0 { parts.append("\(months) мес.") }
        parts.append("\(days) дн.")
        return parts.joined(separator: " ")
    }

    private func datePickerRow(title: String, date: Binding<Date>) -> some View {
        HStack(spacing: 12) {
            Text(theme.label(title))
                .font(theme.bodyFont(14, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.text)
            Spacer()
            DatePicker(title, selection: date, displayedComponents: [.date])
                .labelsHidden()
                .tint(theme.isNothing ? theme.red : theme.primary)
        }
        .padding(.horizontal, 14)
        .frame(height: 56)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                .fill(theme.surfaceContainerHigh)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
        )
    }

    private func fullDateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "EEEE, d MMMM yyyy"
        return formatter.string(from: date).capitalized
    }
}

// MARK: - Percentage calculator

private struct PercentTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var mode: Int = 0
    @State private var firstText: String = "20"
    @State private var secondText: String = "150"

    private var result: (value: String, explanation: String) {
        guard let first = toolParseNumber(firstText),
              let second = toolParseNumber(secondText) else {
            return ("—", "Введи оба числа")
        }
        switch mode {
        case 0:
            let value = second * first / 100
            return (toolFormatNumber(value),
                    "\(toolFormatNumber(first))% от \(toolFormatNumber(second))")
        case 1:
            guard second != 0 else { return ("—", "Деление на ноль") }
            let value = first / second * 100
            return ("\(toolFormatNumber(value))%",
                    "\(toolFormatNumber(first)) — это столько от \(toolFormatNumber(second))")
        default:
            guard first != 0 else { return ("—", "Деление на ноль") }
            let change = (second - first) / abs(first) * 100
            let sign = change > 0 ? "+" : ""
            return ("\(sign)\(toolFormatNumber(change))%",
                    "Изменение с \(toolFormatNumber(first)) до \(toolFormatNumber(second))")
        }
    }

    private var firstLabel: String {
        switch mode {
        case 0: return "Процент, %"
        case 1: return "Часть"
        default: return "Было"
        }
    }
    private var secondLabel: String {
        switch mode {
        case 0: return "От числа"
        case 1: return "Целое"
        default: return "Стало"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                SegmentedControl(theme: theme,
                                 options: ["% от числа", "Сколько %", "Изменение"],
                                 selection: $mode, haptics: prefs.haptics.wrappedValue)
                    .padding(.vertical, 2)
            }
            HStack(spacing: 12) {
                ToolNumberField(theme: theme, title: firstLabel, text: $firstText,
                                icon: "percent")
                ToolNumberField(theme: theme, title: secondLabel, text: $secondText,
                                icon: "number")
            }
            ToolResultCard(theme: theme, title: result.explanation,
                           value: result.value, icon: "percent")
            HStack(spacing: 10) {
                ToolCopyButton(theme: theme, prefs: prefs, text: result.value)
                Spacer()
            }
            Text("Примеры: скидка 20% от 150 ₽, доля 30 из 200, рост цены со 100 до 125.")
                .font(theme.bodyFont(12))
                .foregroundStyle(theme.muted)
        }
    }
}

// MARK: - BMI

private struct BMITool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var heightCm: Double = 175
    @State private var weightKg: Double = 70

    private var bmi: Double {
        let meters = heightCm / 100
        guard meters > 0 else { return 0 }
        return weightKg / (meters * meters)
    }
    private var category: (title: String, color: Color) {
        switch bmi {
        case ..<18.5: return ("Недостаток веса", theme.tertiary)
        case ..<25: return ("Норма", theme.primary)
        case ..<30: return ("Избыток веса", Color(red: 1.0, green: 0.72, blue: 0.25))
        default: return ("Ожирение", theme.errorColor)
        }
    }
    private var healthyRange: String {
        let meters = heightCm / 100
        let low = 18.5 * meters * meters
        let high = 24.9 * meters * meters
        return "\(toolFormatNumber((low * 10).rounded() / 10))–\(toolFormatNumber((high * 10).rounded() / 10)) кг"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ShapeBadge(theme: theme, kind: .flower, icon: "figure.stand",
                           fill: theme.primaryContainer,
                           fg: theme.onPrimaryContainer, size: 64)
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(format: "%.1f", bmi).replacingOccurrences(of: ".", with: ","))
                        .font(theme.titleFont(40))
                        .foregroundStyle(theme.text)
                    Text(theme.label(category.title))
                        .font(theme.bodyFont(14, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(category.color)
                }
                Spacer()
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .fill(theme.surfaceContainerLow)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.bigRadius, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
            )

            // Шкала 14…40
            VStack(alignment: .leading, spacing: 6) {
                WavyProgress(theme: theme,
                             progress: min(max((bmi - 14) / 26, 0), 1),
                             color: category.color, height: 16)
                HStack {
                    Text("14").font(.system(size: 11, design: .monospaced))
                    Spacer()
                    Text("18,5").font(.system(size: 11, design: .monospaced))
                    Spacer()
                    Text("25").font(.system(size: 11, design: .monospaced))
                    Spacer()
                    Text("30").font(.system(size: 11, design: .monospaced))
                    Spacer()
                    Text("40").font(.system(size: 11, design: .monospaced))
                }
                .foregroundStyle(theme.muted)
            }

            toolSliderRow(theme: theme, title: "Рост: \(Int(heightCm)) см",
                          icon: "ruler", value: $heightCm, range: 120...220, step: 1)
            toolSliderRow(theme: theme, title: "Вес: \(Int(weightKg)) кг",
                          icon: "scalemass.fill", value: $weightKg, range: 35...180, step: 0.5)

            ToolResultCard(theme: theme, title: "Норма веса для твоего роста",
                           value: healthyRange, icon: "heart.fill")
            Text("ИМТ — ориентир, а не диагноз: он не учитывает мышцы и телосложение.")
                .font(theme.bodyFont(12))
                .foregroundStyle(theme.muted)
        }
    }
}

// MARK: - Roman numerals

private struct RomanTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var mode: Int = 0 // Число → римские / Римские → число
    @State private var numberText: String = "2027"
    @State private var romanText: String = "MMXXVII"

    private static let pairs: [(Int, String)] = [
        (1000, "M"), (900, "CM"), (500, "D"), (400, "CD"),
        (100, "C"), (90, "XC"), (50, "L"), (40, "XL"),
        (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I"),
    ]

    private func toRoman(_ value: Int) -> String? {
        guard value >= 1, value <= 3999 else { return nil }
        var remaining = value
        var result = ""
        for (amount, symbol) in RomanTool.pairs {
            while remaining >= amount {
                result += symbol
                remaining -= amount
            }
        }
        return result
    }

    private func fromRoman(_ text: String) -> Int? {
        let values: [Character: Int] = ["I": 1, "V": 5, "X": 10, "L": 50,
                                        "C": 100, "D": 500, "M": 1000]
        let chars = Array(text.uppercased().trimmingCharacters(in: .whitespaces))
        guard !chars.isEmpty, chars.allSatisfy({ values[$0] != nil }) else { return nil }
        var total = 0
        for index in 0..<chars.count {
            guard let current = values[chars[index]] else { return nil }
            let next = index + 1 < chars.count ? (values[chars[index + 1]] ?? 0) : 0
            if current < next {
                total -= current
            } else {
                total += current
            }
        }
        // Проверка каноничности: обратное преобразование должно совпасть
        guard total >= 1, total <= 3999, toRoman(total) == String(chars) else { return nil }
        return total
    }

    private var resultText: String {
        if mode == 0 {
            guard let value = Int(numberText.trimmingCharacters(in: .whitespaces)),
                  let roman = toRoman(value) else {
                return "Число от 1 до 3999"
            }
            return roman
        }
        guard let value = fromRoman(romanText) else {
            return "Некорректная запись"
        }
        return String(value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SegmentedControl(theme: theme,
                             options: ["Число → римские", "Римские → число"],
                             selection: $mode, haptics: prefs.haptics.wrappedValue)

            if mode == 0 {
                ToolNumberField(theme: theme, title: "Число (1–3999)",
                                text: $numberText, icon: "number")
                toolSliderRow(theme: theme, title: "Быстрый выбор",
                              icon: "slider.horizontal.3",
                              value: Binding(
                                get: { Double(Int(numberText) ?? 1) },
                                set: { numberText = String(Int($0)) }),
                              range: 1...3999, step: 1)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(theme.label("Римская запись"))
                        .font(theme.bodyFont(12, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.muted)
                    TextField("MMXXVII", text: $romanText)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.characters)
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .foregroundStyle(theme.text)
                        .padding(.horizontal, 14)
                        .frame(height: 56)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                                .fill(theme.surfaceContainerHigh)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                        )
                }
                HStack(spacing: 8) {
                    ForEach(["I", "V", "X", "L", "C", "D", "M"], id: \.self) { symbol in
                        MorphChip(theme: theme, title: symbol, icon: nil,
                                  selected: false, haptics: prefs.haptics.wrappedValue) {
                            romanText += symbol
                        }
                    }
                    Spacer()
                }
            }

            ToolResultCard(theme: theme, title: "Результат", value: resultText,
                           icon: "building.columns.fill")
            HStack(spacing: 10) {
                ToolCopyButton(theme: theme, prefs: prefs, text: resultText)
                MorphChip(theme: theme, title: "Текущий год", icon: "calendar",
                          selected: false, haptics: prefs.haptics.wrappedValue) {
                    let year = Calendar.current.component(.year, from: Date())
                    numberText = String(year)
                    romanText = toRoman(year) ?? romanText
                }
                Spacer()
            }
        }
    }
}

// MARK: - Color mixer

private struct ColorMixerTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var redValue: Double = 0.30
    @State private var greenValue: Double = 0.62
    @State private var blueValue: Double = 1.0
    @State private var hexInput: String = ""

    private var mixedColor: Color {
        Color(red: redValue, green: greenValue, blue: blueValue)
    }
    private var complementary: Color {
        Color(red: 1 - redValue, green: 1 - greenValue, blue: 1 - blueValue)
    }
    private var hslText: String {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        UIColor(mixedColor).getHue(&hue, saturation: &saturation,
                                   brightness: &brightness, alpha: &alpha)
        return "H \(Int((hue * 360).rounded()))° · S \(Int((saturation * 100).rounded()))% · B \(Int((brightness * 100).rounded()))%"
    }
    private var rgbText: String {
        "rgb(\(Int((redValue * 255).rounded())), \(Int((greenValue * 255).rounded())), \(Int((blueValue * 255).rounded())))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                colorPreview(title: "Цвет", color: mixedColor)
                colorPreview(title: "Дополнение", color: complementary)
            }

            channelRow(title: "Красный \(Int((redValue * 255).rounded()))",
                       value: $redValue, tint: Color.red)
            channelRow(title: "Зелёный \(Int((greenValue * 255).rounded()))",
                       value: $greenValue, tint: Color.green)
            channelRow(title: "Синий \(Int((blueValue * 255).rounded()))",
                       value: $blueValue, tint: Color.blue)

            ToolResultCard(theme: theme, title: hslText,
                           value: "\(toolHex(mixedColor)) · \(rgbText)",
                           icon: "paintpalette.fill")

            HStack(spacing: 10) {
                ToolCopyButton(theme: theme, prefs: prefs, text: toolHex(mixedColor),
                               title: "Копировать HEX")
                ToolCopyButton(theme: theme, prefs: prefs, text: rgbText,
                               title: "Копировать RGB")
                Spacer()
            }

            HStack(spacing: 10) {
                TextField("#RRGGBB", text: $hexInput)
                    .autocorrectionDisabled(true)
                    .textInputAutocapitalization(.characters)
                    .font(.system(size: 16, weight: .bold, design: .monospaced))
                    .foregroundStyle(theme.text)
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 18, style: .continuous)
                            .fill(theme.surfaceContainerHigh)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 18, style: .continuous)
                            .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                    )
                MorphChip(theme: theme, title: "Применить", icon: "checkmark",
                          selected: false, haptics: prefs.haptics.wrappedValue) {
                    applyHex()
                }
                MorphChip(theme: theme, title: "Случайный", icon: "dice.fill",
                          selected: false, haptics: prefs.haptics.wrappedValue) {
                    redValue = Double.random(in: 0...1)
                    greenValue = Double.random(in: 0...1)
                    blueValue = Double.random(in: 0...1)
                }
            }
        }
    }

    private func colorPreview(title: String, color: Color) -> some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26, style: .continuous)
                .fill(color)
                .frame(height: 110)
                .overlay(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26, style: .continuous)
                        .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                )
            Text(theme.label(title))
                .font(theme.bodyFont(12, weight: .bold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
            Text(toolHex(color))
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(theme.text)
        }
        .frame(maxWidth: .infinity)
    }

    private func channelRow(title: String, value: Binding<Double>, tint: Color) -> some View {
        HStack(spacing: 12) {
            Circle().fill(tint).frame(width: 14, height: 14)
            Text(theme.label(title))
                .font(theme.bodyFont(13, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.text)
                .frame(width: 128, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            MorphSlider(theme: theme, value: value, range: 0...1, step: 0.004)
        }
    }

    private func applyHex() {
        var cleaned = hexInput.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        if cleaned.count == 3 {
            cleaned = cleaned.map { "\($0)\($0)" }.joined()
        }
        guard cleaned.count == 6, let value = Int(cleaned, radix: 16) else {
            morphHaptic(enabled: prefs.haptics.wrappedValue, style: .heavy)
            return
        }
        redValue = Double((value >> 16) & 0xFF) / 255
        greenValue = Double((value >> 8) & 0xFF) / 255
        blueValue = Double(value & 0xFF) / 255
        morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
    }
}

// MARK: - Age calculator

private struct AgeTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var birthDate: Date = Calendar.current.date(
        byAdding: .year, value: -20, to: Date()) ?? Date()

    private var ageComponents: DateComponents {
        Calendar.current.dateComponents([.year, .month, .day], from: birthDate, to: Date())
    }
    private var totalDays: Int {
        let calendar = Calendar.current
        return calendar.dateComponents([.day],
                                       from: calendar.startOfDay(for: birthDate),
                                       to: calendar.startOfDay(for: Date())).day ?? 0
    }
    private var nextBirthday: (date: Date, daysLeft: Int, turning: Int) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let birthParts = calendar.dateComponents([.month, .day], from: birthDate)
        var candidateParts = DateComponents()
        candidateParts.year = calendar.component(.year, from: today)
        candidateParts.month = birthParts.month
        candidateParts.day = birthParts.day
        var candidate = calendar.date(from: candidateParts) ?? today
        var turning = (ageComponents.year ?? 0) + 1
        if candidate < today {
            candidateParts.year = (candidateParts.year ?? 0) + 1
            candidate = calendar.date(from: candidateParts) ?? today
        } else if calendar.isDate(candidate, inSameDayAs: today) {
            turning = ageComponents.year ?? 0
        }
        let daysLeft = calendar.dateComponents([.day], from: today, to: candidate).day ?? 0
        return (candidate, daysLeft, turning)
    }
    private var birthWeekday: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "EEEE"
        return formatter.string(from: birthDate).capitalized
    }
    private var zodiac: String {
        let calendar = Calendar.current
        let month = calendar.component(.month, from: birthDate)
        let day = calendar.component(.day, from: birthDate)
        let signs: [(Int, Int, String)] = [
            (1, 20, "Козерог"), (2, 19, "Водолей"), (3, 21, "Рыбы"),
            (4, 20, "Овен"), (5, 21, "Телец"), (6, 21, "Близнецы"),
            (7, 23, "Рак"), (8, 23, "Лев"), (9, 23, "Дева"),
            (10, 23, "Весы"), (11, 22, "Скорпион"), (12, 22, "Стрелец"),
            (12, 32, "Козерог"),
        ]
        for (signMonth, signDay, name) in signs {
            if month < signMonth || (month == signMonth && day < signDay) {
                return name
            }
        }
        return "Козерог"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Text(theme.label("Дата рождения"))
                    .font(theme.bodyFont(14, weight: .semibold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.text)
                Spacer()
                DatePicker("Дата рождения", selection: $birthDate,
                           in: ...Date(), displayedComponents: [.date])
                    .labelsHidden()
                    .tint(theme.isNothing ? theme.red : theme.primary)
            }
            .padding(.horizontal, 14)
            .frame(height: 56)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                    .fill(theme.surfaceContainerHigh)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 20, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
            )

            ToolResultCard(theme: theme, title: "Точный возраст",
                           value: ageText, icon: "birthday.cake.fill")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 10) {
                StatCard(theme: theme, icon: "calendar", title: "Дней прожито",
                         value: "\(totalDays)", subtitle: "всего", kind: .cookie)
                StatCard(theme: theme, icon: "calendar.badge.clock", title: "Недель",
                         value: "\(totalDays / 7)", subtitle: "полных", kind: .arch)
                StatCard(theme: theme, icon: "clock.fill", title: "Часов",
                         value: "\(totalDays * 24)", subtitle: "примерно", kind: .pill)
                StatCard(theme: theme, icon: "heart.fill", title: "Сердцебиений",
                         value: heartbeatText, subtitle: "~70 уд/мин", kind: .flower)
                StatCard(theme: theme, icon: "star.fill", title: "Знак зодиака",
                         value: zodiac, subtitle: birthWeekday, kind: .diamond)
                StatCard(theme: theme, icon: "gift.fill", title: "До дня рождения",
                         value: nextBirthday.daysLeft == 0 ? "Сегодня!" : "\(nextBirthday.daysLeft) дн.",
                         subtitle: "исполнится \(nextBirthday.turning)", kind: .clover)
            }

            if nextBirthday.daysLeft > 0 {
                WavyProgress(theme: theme,
                             progress: 1 - Double(nextBirthday.daysLeft) / 365.0,
                             color: theme.primary, height: 14)
                Text("Следующий день рождения: \(fullDateText(nextBirthday.date))")
                    .font(theme.bodyFont(13))
                    .foregroundStyle(theme.muted)
            } else {
                Text("С днём рождения!")
                    .font(theme.bodyFont(16, weight: .heavy))
                    .foregroundStyle(theme.primary)
            }
        }
    }

    private var ageText: String {
        let years = ageComponents.year ?? 0
        let months = ageComponents.month ?? 0
        let days = ageComponents.day ?? 0
        return "\(years) лет, \(months) мес., \(days) дн."
    }
    private var heartbeatText: String {
        let beats = Double(totalDays) * 24 * 60 * 70
        if beats >= 1_000_000 {
            return "\(toolFormatNumber((beats / 1_000_000 * 10).rounded() / 10)) млн"
        }
        return toolFormatNumber(beats)
    }
    private func fullDateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMMM yyyy"
        return formatter.string(from: date)
    }
}

// MARK: - Tip calculator

private struct TipTool: View {
    let theme: MorphTheme
    let prefs: Prefs
    @State private var billText: String = "1500"
    @State private var tipPercent: Double = 10
    @State private var peopleCount: Double = 2
    @State private var roundUp: Bool = false

    private var bill: Double { toolParseNumber(billText) ?? 0 }
    private var tipAmount: Double { bill * tipPercent / 100 }
    private var total: Double { bill + tipAmount }
    private var perPerson: Double {
        let raw = total / max(peopleCount, 1)
        return roundUp ? ceil(raw / 10) * 10 : raw
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ToolNumberField(theme: theme, title: "Сумма счёта, ₽",
                            text: $billText, icon: "banknote")

            HStack(spacing: 8) {
                ForEach([0, 5, 10, 15, 20, 25], id: \.self) { preset in
                    MorphChip(theme: theme, title: "\(preset)%", icon: nil,
                              selected: Int(tipPercent) == preset,
                              haptics: prefs.haptics.wrappedValue) {
                        tipPercent = Double(preset)
                    }
                }
                Spacer()
            }
            toolSliderRow(theme: theme, title: "Чаевые: \(Int(tipPercent))%",
                          icon: "percent", value: $tipPercent, range: 0...40, step: 1)
            toolSliderRow(theme: theme, title: "Человек: \(Int(peopleCount))",
                          icon: "person.2.fill", value: $peopleCount, range: 1...12, step: 1)
            toolSwitchRow(theme: theme, title: "Округлять вверх до 10 ₽",
                          icon: "arrow.up.circle", isOn: $roundUp)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                StatCard(theme: theme, icon: "hand.thumbsup.fill", title: "Чаевые",
                         value: moneyText(tipAmount), subtitle: "\(Int(tipPercent))% от счёта",
                         kind: .cookie)
                StatCard(theme: theme, icon: "sum", title: "Итого",
                         value: moneyText(total), subtitle: "с чаевыми", kind: .flower)
            }
            ToolResultCard(theme: theme,
                           title: "С каждого (\(Int(peopleCount)) чел.)",
                           value: moneyText(perPerson), icon: "person.2.fill")
            HStack(spacing: 10) {
                ToolCopyButton(theme: theme, prefs: prefs,
                               text: "С каждого: \(moneyText(perPerson)) (итого \(moneyText(total)))")
                Spacer()
            }
        }
    }

    private func moneyText(_ value: Double) -> String {
        "\(toolFormatNumber((value * 100).rounded() / 100)) ₽"
    }
}
