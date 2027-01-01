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
    var tags: [String] = []
    var dueDate: Date? = nil
    var repeatKind: Int = 0 // 0 нет, 1 ежедневно, 2 еженедельно
    var archived: Bool = false
    var note: String = ""

    enum CodingKeys: String, CodingKey {
        case id, title, done, priority, created, completedDate
        case tags, dueDate, repeatKind, archived, note
    }
    init(id: UUID = UUID(), title: String, done: Bool = false, priority: Int = 1,
         created: Date = Date(), completedDate: Date? = nil, tags: [String] = [],
         dueDate: Date? = nil, repeatKind: Int = 0, archived: Bool = false,
         note: String = "") {
        self.id = id; self.title = title; self.done = done
        self.priority = priority; self.created = created
        self.completedDate = completedDate; self.tags = tags
        self.dueDate = dueDate; self.repeatKind = repeatKind
        self.archived = archived; self.note = note
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        priority = try c.decodeIfPresent(Int.self, forKey: .priority) ?? 1
        created = try c.decodeIfPresent(Date.self, forKey: .created) ?? Date()
        completedDate = try c.decodeIfPresent(Date.self, forKey: .completedDate)
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        dueDate = try c.decodeIfPresent(Date.self, forKey: .dueDate)
        repeatKind = try c.decodeIfPresent(Int.self, forKey: .repeatKind) ?? 0
        archived = try c.decodeIfPresent(Bool.self, forKey: .archived) ?? false
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}

struct Habit: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var days: [String] = [] // "yyyy-MM-dd"
    var created: Date = Date()
    var weeklyGoal: Int = 7
    var colorIndex: Int = 0
    var frozenDays: [String] = []
    var category: String = ""
    var reminderHour: Int = -1

    enum CodingKeys: String, CodingKey {
        case id, title, days, created, weeklyGoal, colorIndex
        case frozenDays, category, reminderHour
    }
    init(id: UUID = UUID(), title: String, days: [String] = [],
         created: Date = Date(), weeklyGoal: Int = 7, colorIndex: Int = 0,
         frozenDays: [String] = [], category: String = "",
         reminderHour: Int = -1) {
        self.id = id; self.title = title; self.days = days
        self.created = created; self.weeklyGoal = weeklyGoal
        self.colorIndex = colorIndex; self.frozenDays = frozenDays
        self.category = category; self.reminderHour = reminderHour
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        days = try c.decodeIfPresent([String].self, forKey: .days) ?? []
        created = try c.decodeIfPresent(Date.self, forKey: .created) ?? Date()
        weeklyGoal = try c.decodeIfPresent(Int.self, forKey: .weeklyGoal) ?? 7
        colorIndex = try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0
        frozenDays = try c.decodeIfPresent([String].self, forKey: .frozenDays) ?? []
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? ""
        reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? -1
    }
    func isFrozen(on date: Date) -> Bool {
        frozenDays.contains(Store.dayKey(date))
    }
    /// Longest run of done/frozen days ever.
    var bestStreak: Int {
        let all = Set(days).union(frozenDays).sorted()
        guard !all.isEmpty else { return 0 }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        var best = 1
        var run = 1
        var prev: Date? = nil
        for key in all {
            guard let date = f.date(from: key) else { continue }
            if let p = prev,
               let next = Calendar.current.date(byAdding: .day, value: 1, to: p),
               Calendar.current.isDate(next, inSameDayAs: date) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            prev = date
        }
        return best
    }
    /// Done count in the current calendar week.
    var doneThisWeek: Int {
        let cal = Calendar.current
        guard let week = cal.dateInterval(of: .weekOfYear, for: Date()) else { return 0 }
        return days.filter { key in
            let f = DateFormatter()
            f.calendar = Calendar(identifier: .gregorian)
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = "yyyy-MM-dd"
            guard let d = f.date(from: key) else { return false }
            return week.contains(d)
        }.count
    }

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
        while isDone(on: cursor) || isFrozen(on: cursor) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return count
    }
}

struct CheckItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String = ""
    var done: Bool = false
}

struct Note: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String = ""
    var body: String = ""
    var mood: Int = 0 // index into Note.moods
    var updated: Date = Date()
    var pinned: Bool = false
    var colorIndex: Int = 0
    var tags: [String] = []
    var folder: String = ""
    var checklist: [CheckItem] = []
    var drawingStrokes: [[Double]] = [] // flattened normalized x,y pairs
    var voiceFile: String = ""

    enum CodingKeys: String, CodingKey {
        case id, title, body, mood, updated, pinned, colorIndex
        case tags, folder, checklist, drawingStrokes, voiceFile
    }
    init(id: UUID = UUID(), title: String = "", body: String = "",
         mood: Int = 0, updated: Date = Date(), pinned: Bool = false,
         colorIndex: Int = 0, tags: [String] = [], folder: String = "",
         checklist: [CheckItem] = [], drawingStrokes: [[Double]] = [],
         voiceFile: String = "") {
        self.id = id; self.title = title; self.body = body
        self.mood = mood; self.updated = updated; self.pinned = pinned
        self.colorIndex = colorIndex; self.tags = tags; self.folder = folder
        self.checklist = checklist; self.drawingStrokes = drawingStrokes
        self.voiceFile = voiceFile
    }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        mood = try c.decodeIfPresent(Int.self, forKey: .mood) ?? 0
        updated = try c.decodeIfPresent(Date.self, forKey: .updated) ?? Date()
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        colorIndex = try c.decodeIfPresent(Int.self, forKey: .colorIndex) ?? 0
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        folder = try c.decodeIfPresent(String.self, forKey: .folder) ?? ""
        checklist = try c.decodeIfPresent([CheckItem].self, forKey: .checklist) ?? []
        drawingStrokes = try c.decodeIfPresent([[Double]].self, forKey: .drawingStrokes) ?? []
        voiceFile = try c.decodeIfPresent(String.self, forKey: .voiceFile) ?? ""
    }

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
    @Published var focusHistory: [String: Int] = [:] // dayKey -> minutes
    @Published var focusGoalMinutes: Int = 60
    private var focusDay: String = ""

    private let defaults = UserDefaults.standard
    private enum Key {
        static let tasks = "morph.tasks"
        static let habits = "morph.habits"
        static let notes = "morph.notes"
        static let focus = "morph.focus"
        static let focusHistory = "morph.focusHistory"
        static let focusGoal = "morph.focusGoal"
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
    var activeTasks: Int { tasks.filter { !$0.done && !$0.archived }.count }
    var archivedTasks: Int { tasks.filter { $0.archived }.count }
    var allTags: [String] {
        Array(Set(tasks.flatMap { $0.tags })).sorted()
    }
    var weekFocus: [(day: String, minutes: Int)] {
        let cal = Calendar.current
        return (0..<7).reversed().compactMap { offset in
            guard let date = cal.date(byAdding: .day, value: -offset, to: Date())
            else { return nil }
            let key = Store.dayKey(date)
            return (day: key, minutes: focusHistory[key] ?? 0)
        }
    }
    var tasksDoneThisWeek: Int {
        let cal = Calendar.current
        guard let week = cal.dateInterval(of: .weekOfYear, for: Date()) else { return 0 }
        return tasks.filter { task in
            guard task.done, let done = task.completedDate else { return false }
            return week.contains(done)
        }.count
    }
    func setFocusGoal(_ minutes: Int) {
        focusGoalMinutes = min(600, max(5, minutes))
        defaults.set(focusGoalMinutes, forKey: Key.focusGoal)
    }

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

    func addTaskFull(title: String, priority: Int, tags: [String],
                     dueDate: Date?, repeatKind: Int, note: String) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        tasks.insert(TaskItem(title: clean, priority: priority, tags: tags,
                              dueDate: dueDate, repeatKind: repeatKind,
                              note: note), at: 0)
        saveTasks()
    }
    func updateTask(_ task: TaskItem) {
        guard let i = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[i] = task
        saveTasks()
    }
    func archiveTask(_ task: TaskItem) {
        guard let i = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[i].archived.toggle()
        saveTasks()
    }
    func addHabitFull(title: String, weeklyGoal: Int, colorIndex: Int,
                      category: String, reminderHour: Int) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        habits.append(Habit(title: clean, weeklyGoal: weeklyGoal,
                            colorIndex: colorIndex, category: category,
                            reminderHour: reminderHour))
        saveHabits()
    }
    func updateHabit(_ habit: Habit) {
        guard let i = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        habits[i] = habit
        saveHabits()
    }
    func toggleHabitFreezeToday(_ habit: Habit) {
        guard let i = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        let key = Store.dayKey(Date())
        if let pos = habits[i].frozenDays.firstIndex(of: key) {
            habits[i].frozenDays.remove(at: pos)
        } else {
            habits[i].frozenDays.append(key)
        }
        saveHabits()
    }
    func duplicateNote(_ note: Note) {
        var copy = note
        copy.id = UUID()
        copy.title = note.title.isEmpty ? "Копия" : note.title + " (копия)"
        copy.updated = Date()
        copy.voiceFile = ""
        notes.insert(copy, at: 0)
        saveNotes()
    }
    func togglePinNote(_ note: Note) {
        guard let i = notes.firstIndex(where: { $0.id == note.id }) else { return }
        notes[i].pinned.toggle()
        saveNotes()
    }

    // MARK: Export / import / section reset

    private struct ExportBundle: Codable {
        var tasks: [TaskItem]
        var habits: [Habit]
        var notes: [Note]
        var focusHistory: [String: Int]
    }
    func exportJSON() -> String {
        let bundle = ExportBundle(tasks: tasks, habits: habits, notes: notes,
                                  focusHistory: focusHistory)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(bundle),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }
    func importJSON(_ text: String) -> Bool {
        guard let data = text.data(using: .utf8),
              let bundle = try? JSONDecoder().decode(ExportBundle.self, from: data)
        else { return false }
        tasks = bundle.tasks
        habits = bundle.habits
        notes = bundle.notes
        focusHistory = bundle.focusHistory
        saveAll()
        return true
    }
    func resetSection(_ name: String) {
        switch name {
        case "tasks": tasks = []
        case "habits": habits = []
        case "notes": notes = []
        case "focus":
            focusSessionsToday = 0; focusMinutesToday = 0
            focusSessionsTotal = 0; focusMinutesTotal = 0
            focusHistory = [:]
        default: break
        }
        saveAll()
    }

    // MARK: Focus

    func addFocusSession(minutes: Int) {
        rollFocusDayIfNeeded()
        focusSessionsToday += 1
        focusMinutesToday += minutes
        focusSessionsTotal += 1
        focusMinutesTotal += minutes
        let key = Store.dayKey(Date())
        focusHistory[key, default: 0] += minutes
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
        focusHistory = [:]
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
        focusHistory = decode([String: Int].self, key: Key.focusHistory) ?? [:]
        let goal = defaults.integer(forKey: Key.focusGoal)
        if goal > 0 { focusGoalMinutes = goal }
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
        defaults.set(encode(focusHistory), forKey: Key.focusHistory)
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
                 body: "Это приложение полностью меняет свой характер одной кнопкой: яркий Material 3 Expressive или строгий Nothing UI с точечной матрицей.\n\nВсё работает офлайн: дела, привычки, фокус, заметки, лаборатория и инструменты.",
                 mood: 0),
        ]
    }
}
