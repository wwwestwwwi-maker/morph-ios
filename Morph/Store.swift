import Foundation
import SwiftUI

// MARK: - Models

struct TaskItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var done: Bool = false
    var priority: Int = 1 // 0 низкая, 1 обычная, 2 высокая
    var created: Date = Date()
    var completedDate: Date? = nil
}

struct Habit: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var days: [String] = [] // "yyyy-MM-dd"
    var created: Date = Date()

    func isDone(on date: Date) -> Bool {
        days.contains(Store.dayKey(date))
    }
    /// Consecutive days ending today (or yesterday, if today not yet done).
    var streak: Int {
        let cal = Calendar.current
        var cursor = Date()
        if !isDone(on: cursor) {
            guard let yesterday = cal.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = yesterday
            if !isDone(on: cursor) { return 0 }
        }
        var count = 0
        while isDone(on: cursor) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }
}

struct Note: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String = ""
    var body: String = ""
    var mood: Int = 0 // index into Note.moods
    var updated: Date = Date()

    static let moods: [(icon: String, title: String)] = [
        ("sparkles", "Идея"),
        ("heart.fill", "Важное"),
        ("bolt.fill", "Энергия"),
        ("moon.fill", "Спокойно"),
        ("flame.fill", "Срочно"),
        ("leaf.fill", "Отдых"),
    ]
    func moodColor(theme: MorphTheme) -> Color {
        if theme.isNothing { return mood == 4 ? theme.red : theme.text }
        let colors: [Color] = [
            Color(red: 1.0, green: 0.78, blue: 0.25),
            Color(red: 1.0, green: 0.45, blue: 0.60),
            Color(red: 0.30, green: 0.80, blue: 1.0),
            Color(red: 0.62, green: 0.52, blue: 1.0),
            Color(red: 1.0, green: 0.45, blue: 0.35),
            Color(red: 0.35, green: 0.90, blue: 0.60),
        ]
        return colors[min(max(mood, 0), colors.count - 1)]
    }
}

// MARK: - Store (Codable + UserDefaults, fully offline)

final class Store: ObservableObject {
    @Published var tasks: [TaskItem] = []
    @Published var habits: [Habit] = []
    @Published var notes: [Note] = []

    @Published var focusSessionsToday: Int = 0
    @Published var focusMinutesToday: Int = 0
    @Published var focusSessionsTotal: Int = 0
    @Published var focusMinutesTotal: Int = 0
    private var focusDay: String = ""

    private let defaults = UserDefaults.standard
    private enum Key {
        static let tasks = "morph.tasks"
        static let habits = "morph.habits"
        static let notes = "morph.notes"
        static let focus = "morph.focus"
        static let seeded = "morph.seeded"
    }

    private struct FocusStats: Codable {
        var day: String
        var sessionsToday: Int
        var minutesToday: Int
        var sessionsTotal: Int
        var minutesTotal: Int
    }

    init() {
        load()
        if !defaults.bool(forKey: Key.seeded) {
            seed()
            defaults.set(true, forKey: Key.seeded)
            saveAll()
        }
        rollFocusDayIfNeeded()
    }

    static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    // MARK: Derived stats

    var tasksDoneToday: Int {
        let cal = Calendar.current
        return tasks.filter { task in
            guard task.done, let done = task.completedDate else { return false }
            return cal.isDateInToday(done)
        }.count
    }
    var bestStreak: Int { habits.map { $0.streak }.max() ?? 0 }
    var activeTasks: Int { tasks.filter { !$0.done }.count }

    // MARK: Tasks

    func addTask(title: String, priority: Int) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        tasks.insert(TaskItem(title: clean, priority: priority), at: 0)
        saveTasks()
    }
    func toggleTask(_ task: TaskItem) {
        guard let i = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[i].done.toggle()
        tasks[i].completedDate = tasks[i].done ? Date() : nil
        saveTasks()
    }
    func deleteTask(_ task: TaskItem) {
        tasks.removeAll { $0.id == task.id }
        saveTasks()
    }
    func clearDoneTasks() {
        tasks.removeAll { $0.done }
        saveTasks()
    }

    // MARK: Habits

    func addHabit(title: String) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        habits.append(Habit(title: clean))
        saveHabits()
    }
    func toggleHabitToday(_ habit: Habit) {
        guard let i = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        let key = Store.dayKey(Date())
        if let pos = habits[i].days.firstIndex(of: key) {
            habits[i].days.remove(at: pos)
        } else {
            habits[i].days.append(key)
        }
        saveHabits()
    }
    func deleteHabit(_ habit: Habit) {
        habits.removeAll { $0.id == habit.id }
        saveHabits()
    }

    // MARK: Notes

    func upsertNote(_ note: Note) {
        var copy = note
        copy.updated = Date()
        if let i = notes.firstIndex(where: { $0.id == note.id }) {
            notes[i] = copy
        } else {
            notes.insert(copy, at: 0)
        }
        notes.sort { $0.updated > $1.updated }
        saveNotes()
    }
    func deleteNote(_ note: Note) {
        notes.removeAll { $0.id == note.id }
        saveNotes()
    }

    // MARK: Focus

    func addFocusSession(minutes: Int) {
        rollFocusDayIfNeeded()
        focusSessionsToday += 1
        focusMinutesToday += minutes
        focusSessionsTotal += 1
        focusMinutesTotal += minutes
        saveFocus()
    }
    private func rollFocusDayIfNeeded() {
        let today = Store.dayKey(Date())
        if focusDay != today {
            focusDay = today
            focusSessionsToday = 0
            focusMinutesToday = 0
            saveFocus()
        }
    }

    // MARK: Reset

    func resetAll() {
        tasks = []
        habits = []
        notes = []
        focusSessionsToday = 0
        focusMinutesToday = 0
        focusSessionsTotal = 0
        focusMinutesTotal = 0
        focusDay = Store.dayKey(Date())
        saveAll()
    }

    // MARK: Persistence

    private func encode<T: Encodable>(_ value: T) -> Data? {
        try? JSONEncoder().encode(value)
    }
    private func decode<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
    private func load() {
        tasks = decode([TaskItem].self, key: Key.tasks) ?? []
        habits = decode([Habit].self, key: Key.habits) ?? []
        notes = decode([Note].self, key: Key.notes) ?? []
        if let f = decode(FocusStats.self, key: Key.focus) {
            focusDay = f.day
            focusSessionsToday = f.sessionsToday
            focusMinutesToday = f.minutesToday
            focusSessionsTotal = f.sessionsTotal
            focusMinutesTotal = f.minutesTotal
        }
    }
    private func saveTasks() { defaults.set(encode(tasks), forKey: Key.tasks) }
    private func saveHabits() { defaults.set(encode(habits), forKey: Key.habits) }
    private func saveNotes() { defaults.set(encode(notes), forKey: Key.notes) }
    private func saveFocus() {
        let f = FocusStats(day: focusDay,
                           sessionsToday: focusSessionsToday,
                           minutesToday: focusMinutesToday,
                           sessionsTotal: focusSessionsTotal,
                           minutesTotal: focusMinutesTotal)
        defaults.set(encode(f), forKey: Key.focus)
    }
    private func saveAll() {
        saveTasks(); saveHabits(); saveNotes(); saveFocus()
    }

    private func seed() {
        tasks = [
            TaskItem(title: "Попробовать переключить стиль на Nothing UI", priority: 2),
            TaskItem(title: "Сделать первую фокус-сессию на 25 минут", priority: 1),
            TaskItem(title: "Записать одну идею в заметки", priority: 0),
        ]
        habits = [
            Habit(title: "Вода с утра"),
            Habit(title: "10 минут движения"),
            Habit(title: "Без телефона перед сном"),
        ]
        notes = [
            Note(title: "Добро пожаловать в MORPH",
                 body: "Это приложение полностью меняет свой характер одной кнопкой: яркий Material 3 Expressive или строгий Nothing UI с точечной матрицей.\n\nВсё работает офлайн: дела, привычки, фокус-таймер, заметки и лаборатория с частицами и синтезатором.",
                 mood: 0),
        ]
    }
}
