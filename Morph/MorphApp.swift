import SwiftUI

@main
struct MorphApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @AppStorage("morph.style") private var styleRaw: String = AppStyle.material.rawValue
    @AppStorage("morph.accent") private var accentRaw: String = AccentChoice.mint.rawValue
    @AppStorage("morph.dark") private var dark: Bool = true
    @AppStorage("morph.haptics") private var haptics: Bool = true
    @AppStorage("morph.customAccentHex") private var customAccentHex: String = "#1AD994"
    @AppStorage("morph.useCustomAccent") private var useCustomAccent: Bool = false
    @AppStorage("morph.shapeStyle") private var shapeStyle: Int = 0
    @AppStorage("morph.animSpeed") private var animSpeed: Double = 1.0

    @StateObject private var store = Store()
    @State private var selectedTab: Int = 0

    private var prefs: Prefs {
        Prefs(
            style: Binding(
                get: { AppStyle(rawValue: styleRaw) ?? .material },
                set: { styleRaw = $0.rawValue }
            ),
            accent: Binding(
                get: { AccentChoice(rawValue: accentRaw) ?? .mint },
                set: { accentRaw = $0.rawValue }
            ),
            dark: $dark,
            haptics: $haptics,
            customAccentHex: $customAccentHex,
            useCustomAccent: $useCustomAccent,
            shapeStyle: $shapeStyle,
            animSpeed: $animSpeed
        )
    }

    private var theme: MorphTheme {
        MorphTheme(style: prefs.style.wrappedValue,
                   accentChoice: prefs.accent.wrappedValue,
                   dark: dark,
                   customHex: useCustomAccent ? customAccentHex : nil,
                   shapeStyle: shapeStyle,
                   animSpeed: animSpeed)
    }

    private let tabs: [(icon: String, title: String)] = [
        ("house.fill", "Главная"),
        ("timer", "Фокус"),
        ("checklist", "Дела"),
        ("note.text", "Заметки"),
        ("flask.fill", "Лаборатория"),
        ("wrench.and.screwdriver.fill", "Инструменты"),
    ]

    var body: some View {
        let theme = self.theme
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case 1: FocusView(theme: theme, prefs: prefs)
                case 2: TasksView(theme: theme, prefs: prefs)
                case 3: NotesView(theme: theme, prefs: prefs)
                case 4: LabView(theme: theme, prefs: prefs)
                case 5: ToolsView(theme: theme, prefs: prefs)
                default: HomeView(theme: theme, prefs: prefs,
                                  selectedTab: $selectedTab)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: 86)
            }
            navigationBar(theme: theme)
        }
        .background(theme.bg.ignoresSafeArea())
        .tint(theme.isNothing ? theme.red : theme.primary)
        .preferredColorScheme(dark ? .dark : .light)
        .environmentObject(store)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: styleRaw)
        .animation(.easeInOut(duration: 0.35), value: accentRaw)
        .animation(.easeInOut(duration: 0.35), value: customAccentHex)
        .animation(.easeInOut(duration: 0.35), value: dark)
    }

    /// Material 3 navigation bar: tonal surface, morphing pill indicator
    /// behind the active icon. Nothing: black bar, red dot, mono labels.
    private func navigationBar(theme: MorphTheme) -> some View {
        HStack(spacing: 2) {
            ForEach(Array(tabs.enumerated()), id: \.offset) { index, tab in
                let selected = selectedTab == index
                Button {
                    morphHapticSelection(enabled: haptics)
                    withAnimation(theme.bouncySpring) { selectedTab = index }
                } label: {
                    VStack(spacing: 3) {
                        ZStack {
                            if selected {
                                Capsule()
                                    .fill(theme.isNothing
                                          ? theme.surface2
                                          : theme.secondaryContainer)
                                    .frame(width: 52, height: 30)
                            }
                            Image(systemName: tab.icon)
                                .font(.system(size: 19,
                                              weight: selected ? .bold : .regular))
                                .foregroundStyle(selected
                                                 ? (theme.isNothing
                                                    ? theme.text
                                                    : theme.onSecondaryContainer)
                                                 : theme.onSurfaceVariant)
                            if index == 2 && store.activeTasks > 0 {
                                Text("\(store.activeTasks)")
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundStyle(theme.isNothing
                                                     ? Color.white
                                                     : theme.onPrimary)
                                    .padding(.horizontal, 5)
                                    .frame(minWidth: 16, minHeight: 16)
                                    .background(Capsule().fill(
                                        theme.isNothing ? theme.red : theme.primary))
                                    .offset(x: 18, y: -12)
                            }
                            if theme.isNothing && selected {
                                Circle().fill(theme.red)
                                    .frame(width: 5, height: 5)
                                    .offset(x: 20, y: -11)
                            }
                        }
                        .frame(height: 32)
                        Text(theme.isNothing ? tab.title.uppercased() : tab.title)
                            .font(theme.bodyFont(10,
                                                 weight: selected ? .bold : .medium))
                            .tracking(theme.isNothing ? 0.8 : 0)
                            .foregroundStyle(selected ? theme.text
                                             : theme.onSurfaceVariant)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(theme.isNothing ? theme.bg : theme.surfaceContainer)
        .overlay(alignment: .top) {
            if theme.isNothing {
                Rectangle().fill(theme.line).frame(height: 1)
            }
        }
    }
}
