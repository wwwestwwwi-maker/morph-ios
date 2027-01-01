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
            haptics: $haptics
        )
    }

    private var theme: MorphTheme {
        MorphTheme(style: prefs.style.wrappedValue,
                   accentChoice: prefs.accent.wrappedValue,
                   dark: dark)
    }

    var body: some View {
        let theme = self.theme
        TabView(selection: $selectedTab) {
            HomeView(theme: theme, prefs: prefs, selectedTab: $selectedTab)
                .tabItem { Label("Главная", systemImage: "house.fill") }
                .tag(0)
            FocusView(theme: theme, prefs: prefs)
                .tabItem { Label("Фокус", systemImage: "timer") }
                .tag(1)
            TasksView(theme: theme, prefs: prefs)
                .tabItem { Label("Дела", systemImage: "checklist") }
                .tag(2)
            NotesView(theme: theme, prefs: prefs)
                .tabItem { Label("Заметки", systemImage: "note.text") }
                .tag(3)
            LabView(theme: theme, prefs: prefs)
                .tabItem { Label("Лаборатория", systemImage: "flask.fill") }
                .tag(4)
        }
        .tint(theme.isNothing ? theme.red : theme.accent)
        .toolbarBackground(theme.surface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .preferredColorScheme(dark ? .dark : .light)
        .environmentObject(store)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: styleRaw)
        .animation(.easeInOut(duration: 0.35), value: accentRaw)
        .animation(.easeInOut(duration: 0.35), value: dark)
    }
}
