import SwiftUI
import UserNotifications

// MARK: - Local notifications (tasks by due date, habits daily)

fileprivate enum TaskNotify {
    static func taskID(_ id: UUID) -> String { "morph.task.\(id.uuidString)" }
    static func habitID(_ id: UUID) -> String { "morph.habit.\(id.uuidString)" }

    static func requestPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    static func scheduleTask(id: UUID, title: String, date: Date) {
        cancelTask(id: id)
        guard date > Date() else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "MORPH · Задача"
            content.body = title
            content.sound = .default
            let parts = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: taskID(id),
                                                content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }
    }

    static func cancelTask(id: UUID) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [taskID(id)])
    }

    static func scheduleHabit(id: UUID, title: String, hour: Int) {
        cancelHabit(id: id)
        guard hour >= 0 && hour <= 23 else { return }
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "MORPH · Привычка"
            content.body = title
            content.sound = .default
            var parts = DateComponents()
            parts.hour = hour
            parts.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
            let request = UNNotificationRequest(identifier: habitID(id),
                                                content: content, trigger: trigger)
            center.add(request, withCompletionHandler: nil)
        }
    }

    static func cancelHabit(id: UUID) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [habitID(id)])
    }
}

// MARK: - Habit palette / categories (shared inside this file)

fileprivate func habitColor(theme: MorphTheme, index: Int) -> Color {
    if theme.isNothing {
        let mono: [Color] = [theme.red, theme.text, theme.muted, theme.text,
                             theme.red, theme.muted, theme.text, theme.red]
        return mono[min(max(index, 0), mono.count - 1)]
    }
    let colors: [Color] = [
        Color(red: 0.20, green: 0.90, blue: 0.62),
        Color(red: 0.30, green: 0.62, blue: 1.00),
        Color(red: 0.68, green: 0.45, blue: 1.00),
        Color(red: 1.00, green: 0.50, blue: 0.55),
        Color(red: 1.00, green: 0.72, blue: 0.22),
        Color(red: 0.25, green: 0.82, blue: 0.90),
        Color(red: 1.00, green: 0.55, blue: 0.30),
        Color(red: 0.55, green: 0.88, blue: 0.35),
    ]
    return colors[min(max(index, 0), colors.count - 1)]
}

fileprivate let habitCategories: [String] = [
    "Здоровье", "Спорт", "Работа", "Учёба", "Дом", "Творчество", "Другое",
]

fileprivate let habitShapes: [ExpressiveShapeKind] = [
    .cookie, .clover, .flower, .bun, .arch, .diamond, .blob, .squircle,
]

// MARK: - Task templates

fileprivate struct TaskTemplate: Identifiable {
    var id: String { title }
    let title: String
    let subtitle: String
    let icon: String
    let priority: Int
    let tags: [String]
    let repeatKind: Int
    let noteText: String
}

fileprivate let taskTemplates: [TaskTemplate] = [
    TaskTemplate(title: "Сделать зарядку", subtitle: "Каждый день · здоровье",
                 icon: "figure.run", priority: 1, tags: ["здоровье"],
                 repeatKind: 1, noteText: "10 минут: разминка, приседания, растяжка."),
    TaskTemplate(title: "Прочитать 20 страниц", subtitle: "Каждый день · учёба",
                 icon: "book.fill", priority: 1, tags: ["учёба"],
                 repeatKind: 1, noteText: ""),
    TaskTemplate(title: "Полить цветы", subtitle: "Каждую неделю · дом",
                 icon: "leaf.fill", priority: 0, tags: ["дом"],
                 repeatKind: 2, noteText: ""),
    TaskTemplate(title: "Позвонить родителям", subtitle: "Каждую неделю · семья",
                 icon: "phone.fill", priority: 2, tags: ["семья"],
                 repeatKind: 2, noteText: ""),
    TaskTemplate(title: "План на неделю", subtitle: "Каждую неделю · работа",
                 icon: "calendar", priority: 2, tags: ["работа"],
                 repeatKind: 2, noteText: "Выписать 3 главные цели недели."),
    TaskTemplate(title: "Разобрать почту и сообщения", subtitle: "Один раз · работа",
                 icon: "envelope.fill", priority: 1, tags: ["работа"],
                 repeatKind: 0, noteText: "Ответить на всё важное, остальное — в архив."),
    TaskTemplate(title: "Купить продукты", subtitle: "Один раз · дом",
                 icon: "cart.fill", priority: 1, tags: ["дом"],
                 repeatKind: 0, noteText: "Молоко, яйца, хлеб, овощи."),
    TaskTemplate(title: "Убраться дома", subtitle: "Каждую неделю · дом",
                 icon: "house.fill", priority: 1, tags: ["дом"],
                 repeatKind: 2, noteText: "Кухня, ванная, полы."),
    TaskTemplate(title: "Сделать резервную копию файлов", subtitle: "Каждую неделю · техника",
                 icon: "externaldrive.fill", priority: 2, tags: ["техника"],
                 repeatKind: 2, noteText: ""),
    TaskTemplate(title: "Вечер без телефона", subtitle: "Каждый день · отдых",
                 icon: "moon.fill", priority: 0, tags: ["отдых"],
                 repeatKind: 1, noteText: "Последний час перед сном — без экрана."),
]

// MARK: - Tasks screen

struct TasksView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store

    @State private var search: String = ""
    @State private var filter: Int = 0        // 0 все, 1 активные, 2 готово
    @State private var sortMode: Int = 0      // 0 приоритет, 1 дата, 2 срок, 3 название
    @State private var viewMode: Int = 0      // 0 список, 1 матрица
    @State private var tagFilter: String = "" // "" = все теги
    @State private var showArchive: Bool = false
    @State private var newTask: String = ""
    @State private var newPriority: Int = 1
    @State private var editingTask: TaskItem? = nil
    @State private var addingTask: Bool = false
    @State private var editingHabit: Habit? = nil
    @State private var addingHabit: Bool = false
    @State private var showTemplates: Bool = false
    @State private var addedTemplates: Set<String> = []
    @State private var confirmClearDone: Bool = false
    @FocusState private var taskFieldFocused: Bool

    private var haptics: Bool { prefs.haptics.wrappedValue }

    // MARK: Derived data

    private var allTags: [String] {
        var seen: [String] = []
        for task in store.tasks where !task.archived {
            for tag in task.tags where !seen.contains(tag) { seen.append(tag) }
        }
        return seen.sorted()
    }

    private var searchedTasks: [TaskItem] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.tasks.filter { task in
            if task.archived { return false }
            if !tagFilter.isEmpty && !task.tags.contains(tagFilter) { return false }
            if query.isEmpty { return true }
            return task.title.lowercased().contains(query)
                || task.note.lowercased().contains(query)
                || task.tags.contains { $0.lowercased().contains(query) }
        }
    }

    private var visibleTasks: [TaskItem] {
        var list = searchedTasks
        switch filter {
        case 1: list = list.filter { !$0.done }
        case 2: list = list.filter { $0.done }
        default: break
        }
        return list.sorted { a, b in
            if a.done != b.done { return !a.done }
            switch sortMode {
            case 1:
                return a.created > b.created
            case 2:
                switch (a.dueDate, b.dueDate) {
                case let (da?, db?): return da < db
                case (_?, nil): return true
                case (nil, _?): return false
                case (nil, nil): return a.priority > b.priority
                }
            case 3:
                return a.title.lowercased() < b.title.lowercased()
            default:
                if a.priority != b.priority { return a.priority > b.priority }
                return a.created > b.created
            }
        }
    }

    private var archivedTasks: [TaskItem] {
        store.tasks.filter { $0.archived }
            .sorted { $0.created > $1.created }
    }

    private var activeCount: Int {
        store.tasks.filter { !$0.done && !$0.archived }.count
    }
    private var doneTodayCount: Int { store.tasksDoneToday }
    private var doneWeekCount: Int {
        let cal = Calendar.current
        guard let weekAgo = cal.date(byAdding: .day, value: -7, to: Date()) else { return 0 }
        return store.tasks.filter { task in
            guard task.done, let doneAt = task.completedDate else { return false }
            return doneAt >= weekAgo
        }.count
    }
    private var overdueCount: Int {
        store.tasks.filter { task in
            guard !task.done, !task.archived, let due = task.dueDate else { return false }
            return due < Date()
        }.count
    }
    private var todayProgress: Double {
        let total = doneTodayCount + activeCount
        guard total > 0 else { return 0 }
        return Double(doneTodayCount) / Double(total)
    }
    private var weekProgress: Double {
        let total = doneWeekCount + activeCount
        guard total > 0 else { return 0 }
        return Double(doneWeekCount) / Double(total)
    }

    // MARK: Body

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            theme.bg.ignoresSafeArea()
            List {
                headerRow
                statsRow
                searchRow
                quickAddRow
                controlsRow
                if !allTags.isEmpty { tagRow }
                if viewMode == 1 {
                    matrixRow
                } else {
                    taskRows
                }
                archiveRow
                templatesRow
                habitsHeaderRow
                habitRows
                bottomSpacerRow
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(theme.bg)

            FABMenu(theme: theme, icon: "plus",
                    items: [(icon: "checkmark.circle.fill", title: "Задача"),
                            (icon: "repeat.circle.fill", title: "Привычка"),
                            (icon: "square.grid.2x2.fill", title: "Шаблон")],
                    haptics: haptics) { index in
                switch index {
                case 0: addingTask = true
                case 1: addingHabit = true
                default: showTemplates = true
                }
            }
            .padding(.trailing, 18)
            .padding(.bottom, 18)
        }
        .sheet(isPresented: $addingTask) {
            TaskFormSheet(theme: theme, prefs: prefs,
                          existing: nil, prefillTitle: newTask)
                .environmentObject(store)
        }
        .sheet(item: $editingTask) { task in
            TaskFormSheet(theme: theme, prefs: prefs,
                          existing: task, prefillTitle: "")
                .environmentObject(store)
        }
        .sheet(isPresented: $addingHabit) {
            HabitFormSheet(theme: theme, prefs: prefs, existing: nil)
                .environmentObject(store)
        }
        .sheet(item: $editingHabit) { habit in
            HabitFormSheet(theme: theme, prefs: prefs, existing: habit)
                .environmentObject(store)
        }
        .sheet(isPresented: $showTemplates) {
            TemplatesSheet(theme: theme, prefs: prefs)
                .environmentObject(store)
        }
        .confirmationDialog("Удалить все выполненные задачи?",
                            isPresented: $confirmClearDone,
                            titleVisibility: .visible) {
            Button("Удалить выполненные", role: .destructive) { clearDone() }
            Button("Отмена", role: .cancel) {}
        }
    }

    private func plainRow<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 6, leading: 18, bottom: 6, trailing: 18))
    }

    private var headerRow: some View {
        plainRow {
            ScreenTitle(theme: theme, title: "Дела",
                        subtitle: "Задачи, сроки и привычки на каждый день")
        }
    }

    private var bottomSpacerRow: some View {
        plainRow { Color.clear.frame(height: 84) }
    }

    // MARK: Stats header

    private var statsRow: some View {
        plainRow {
            MorphCard(theme: theme, radius: theme.bigRadius,
                      fill: theme.isNothing ? theme.surface : theme.surfaceContainerLow) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 12) {
                        ShapeBadge(theme: theme, kind: .flower, icon: "chart.bar.fill",
                                   fill: theme.isNothing ? theme.surface2 : theme.primaryContainer,
                                   fg: theme.isNothing ? theme.red : theme.onPrimaryContainer,
                                   size: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.label("Прогресс дня"))
                                .font(theme.bodyFont(13, weight: .bold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.muted)
                            Text("\(doneTodayCount) готово · \(activeCount) осталось"
                                 + (overdueCount > 0 ? " · \(overdueCount) просрочено" : ""))
                                .font(theme.bodyFont(15, weight: .semibold))
                                .foregroundStyle(theme.text)
                                .lineLimit(2)
                        }
                        Spacer()
                        Text("\(Int((todayProgress * 100).rounded()))%")
                            .font(theme.titleFont(24))
                            .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
                    }
                    WavyProgress(theme: theme, progress: todayProgress,
                                 color: theme.isNothing ? theme.red : theme.primary,
                                 height: 16)
                    HStack(alignment: .top, spacing: 10) {
                        StatCard(theme: theme, icon: "sun.max.fill", title: "Сегодня",
                                 value: "\(Int((todayProgress * 100).rounded()))%",
                                 subtitle: "\(doneTodayCount) задач", kind: .cookie)
                        StatCard(theme: theme, icon: "calendar", title: "Неделя",
                                 value: "\(Int((weekProgress * 100).rounded()))%",
                                 subtitle: "\(doneWeekCount) задач", kind: .clover)
                        StatCard(theme: theme, icon: "flame.fill", title: "Серия",
                                 value: "\(store.bestStreak)",
                                 subtitle: "лучшая, дн.", kind: .bun)
                    }
                }
            }
        }
    }

    private var searchRow: some View {
        plainRow {
            SearchPill(theme: theme, text: $search,
                       placeholder: "Поиск по задачам, заметкам и тегам")
        }
    }

    // MARK: Quick add

    private var quickAddRow: some View {
        plainRow {
            MorphCard(theme: theme, radius: theme.bigRadius,
                      fill: theme.isNothing ? theme.surface : theme.surfaceContainer) {
                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(theme: theme, title: "Новая задача", icon: "plus.circle.fill")
                    HStack(spacing: 10) {
                        TextField("Что нужно сделать?", text: $newTask)
                            .font(theme.bodyFont(16))
                            .foregroundStyle(theme.text)
                            .focused($taskFieldFocused)
                            .submitLabel(.done)
                            .onSubmit { quickAdd() }
                            .padding(.horizontal, 16)
                            .frame(height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 26,
                                                 style: .continuous)
                                    .fill(theme.isNothing ? theme.surface2
                                                          : theme.surfaceContainerHigh)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 26,
                                                 style: .continuous)
                                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                            )
                        CircleIconButton(theme: theme, icon: "plus", filled: true,
                                         haptics: haptics) { quickAdd() }
                    }
                    ConnectedButtonGroup(
                        theme: theme,
                        items: [(icon: "arrow.down", title: "Низкий"),
                                (icon: "minus", title: "Обычный"),
                                (icon: "arrow.up", title: "Высокий")],
                        selection: $newPriority, haptics: haptics)
                    Button {
                        morphHaptic(enabled: haptics, style: .light)
                        addingTask = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 13, weight: .bold))
                            Text(theme.label("Срок, теги, повтор и заметка"))
                                .font(theme.bodyFont(13, weight: .bold))
                                .tracking(theme.labelTracking)
                        }
                        .foregroundStyle(theme.isNothing ? theme.text : theme.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func quickAdd() {
        let clean = newTask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        store.addTask(title: clean, priority: newPriority)
        newTask = ""
        taskFieldFocused = false
        morphHapticSuccess(enabled: haptics)
    }

    // MARK: Filters / sort / view mode

    private var controlsRow: some View {
        plainRow {
            VStack(alignment: .leading, spacing: 12) {
                SegmentedControl(theme: theme,
                                 options: ["Все", "Активные", "Готово"],
                                 selection: $filter, haptics: haptics)
                HStack(spacing: 10) {
                    SegmentedControl(theme: theme,
                                     options: ["Список", "Матрица"],
                                     selection: $viewMode, haptics: haptics)
                    if store.tasks.contains(where: { $0.done && !$0.archived }) {
                        Button {
                            morphHaptic(enabled: haptics, style: .light)
                            confirmClearDone = true
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(theme.errorColor)
                                .frame(width: 46, height: 46)
                                .background(
                                    RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 23,
                                                     style: .continuous)
                                        .fill(theme.isNothing ? theme.surface2
                                                              : theme.surfaceContainerHigh)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Удалить выполненные")
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Text(theme.label("Сортировка:"))
                            .font(theme.bodyFont(12, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                        sortChip(0, title: "Приоритет", icon: "arrow.up.arrow.down")
                        sortChip(1, title: "Дата", icon: "clock")
                        sortChip(2, title: "Срок", icon: "calendar.badge.clock")
                        sortChip(3, title: "Название", icon: "textformat.abc")
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func sortChip(_ value: Int, title: String, icon: String) -> some View {
        MorphChip(theme: theme, title: title, icon: icon,
                  selected: sortMode == value, haptics: haptics) {
            withAnimation { sortMode = value }
        }
    }

    private var tagRow: some View {
        plainRow {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    MorphChip(theme: theme, title: "Все теги", icon: "tag.fill",
                              selected: tagFilter.isEmpty, haptics: haptics) {
                        withAnimation { tagFilter = "" }
                    }
                    ForEach(allTags, id: \.self) { tag in
                        MorphChip(theme: theme, title: "#\(tag)",
                                  selected: tagFilter == tag, haptics: haptics) {
                            withAnimation { tagFilter = (tagFilter == tag ? "" : tag) }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: Task actions

    private func toggle(_ task: TaskItem) {
        morphHaptic(enabled: haptics)
        let wasDone = task.done
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            store.toggleTask(task)
        }
        if wasDone {
            if let due = task.dueDate {
                TaskNotify.scheduleTask(id: task.id, title: task.title, date: due)
            }
        } else {
            TaskNotify.cancelTask(id: task.id)
            if task.repeatKind != 0 { spawnNextOccurrence(of: task) }
            morphHapticSuccess(enabled: haptics)
        }
    }

    private func spawnNextOccurrence(of task: TaskItem) {
        let stepDays = task.repeatKind == 1 ? 1 : 7
        let cal = Calendar.current
        var nextDue = task.dueDate ?? Date()
        var guardCount = 0
        repeat {
            guard let advanced = cal.date(byAdding: .day, value: stepDays, to: nextDue)
            else { break }
            nextDue = advanced
            guardCount += 1
        } while nextDue <= Date() && guardCount < 370
        let before = Set(store.tasks.map { $0.id })
        store.addTaskFull(title: task.title, priority: task.priority, tags: task.tags,
                          dueDate: nextDue, repeatKind: task.repeatKind, note: task.note)
        if let created = store.tasks.first(where: { !before.contains($0.id) }) {
            TaskNotify.scheduleTask(id: created.id, title: created.title, date: nextDue)
        }
    }

    private func delete(_ task: TaskItem) {
        morphHaptic(enabled: haptics, style: .light)
        TaskNotify.cancelTask(id: task.id)
        withAnimation { store.deleteTask(task) }
    }

    private func archive(_ task: TaskItem) {
        morphHaptic(enabled: haptics, style: .light)
        TaskNotify.cancelTask(id: task.id)
        withAnimation { store.archiveTask(task) }
    }

    private func unarchive(_ task: TaskItem) {
        morphHaptic(enabled: haptics, style: .light)
        var copy = task
        copy.archived = false
        withAnimation { store.updateTask(copy) }
        if !copy.done, let due = copy.dueDate {
            TaskNotify.scheduleTask(id: copy.id, title: copy.title, date: due)
        }
    }

    private func clearDone() {
        for task in store.tasks where task.done {
            TaskNotify.cancelTask(id: task.id)
        }
        withAnimation { store.clearDoneTasks() }
    }

    private func addTemplate(_ template: TaskTemplate) {
        store.addTaskFull(title: template.title, priority: template.priority,
                          tags: template.tags, dueDate: nil,
                          repeatKind: template.repeatKind, note: template.noteText)
        addedTemplates.insert(template.title)
        morphHapticSuccess(enabled: haptics)
    }

    // MARK: Task list

    @ViewBuilder
    private var taskRows: some View {
        if visibleTasks.isEmpty {
            plainRow {
                MorphCard(theme: theme) {
                    EmptyState(theme: theme, icon: "checkmark.circle",
                               title: emptyTitle,
                               subtitle: "Добавь задачу выше, через кнопку плюс внизу или из шаблонов.")
                }
            }
        } else {
            ForEach(visibleTasks) { task in
                plainRow { taskRow(task) }
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        Button {
                            toggle(task)
                        } label: {
                            Label(task.done ? "Вернуть" : "Готово",
                                  systemImage: task.done ? "arrow.uturn.backward" : "checkmark")
                        }
                        .tint(theme.isNothing ? theme.red : theme.primary)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            delete(task)
                        } label: {
                            Label("Удалить", systemImage: "trash")
                        }
                        Button {
                            archive(task)
                        } label: {
                            Label("В архив", systemImage: "archivebox.fill")
                        }
                        .tint(theme.isNothing ? theme.muted : theme.secondary)
                    }
            }
        }
    }

    private var emptyTitle: String {
        if !search.isEmpty { return "Ничего не нашлось" }
        if !tagFilter.isEmpty { return "Нет задач с тегом #\(tagFilter)" }
        return filter == 2 ? "Пока ничего не выполнено" : "Список пуст"
    }

    private func taskRow(_ task: TaskItem) -> some View {
        MorphCard(theme: theme, radius: theme.isNothing ? 18 : 28, fill: taskFill(task), padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                Button {
                    toggle(task)
                } label: {
                    ZStack {
                        if theme.isNothing {
                            Circle()
                                .stroke(task.done ? theme.text : theme.faint, lineWidth: 2)
                                .frame(width: 30, height: 30)
                            if task.done {
                                Circle().fill(theme.red).frame(width: 14, height: 14)
                            }
                        } else {
                            ExpressiveShape(kind: priorityShape(task.priority))
                                .fill(task.done ? theme.primary : theme.surfaceContainerHighest)
                                .frame(width: 42, height: 42)
                            Image(systemName: task.done ? "checkmark" : priorityIcon(task.priority))
                                .font(.system(size: 15, weight: .heavy))
                                .foregroundStyle(task.done ? theme.onPrimary
                                                           : theme.onSurfaceVariant)
                        }
                    }
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(task.done ? "Снять отметку" : "Выполнить")

                VStack(alignment: .leading, spacing: 5) {
                    Text(task.title)
                        .font(theme.bodyFont(16, weight: .semibold))
                        .foregroundStyle(task.done ? theme.muted : theme.text)
                        .strikethrough(task.done)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)
                    taskMeta(task)
                    if !task.note.isEmpty {
                        Text(task.note)
                            .font(theme.bodyFont(13))
                            .foregroundStyle(theme.muted)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(theme.muted)
                    .padding(.top, 6)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                morphHaptic(enabled: haptics, style: .light)
                editingTask = task
            }
        }
        .contextMenu {
            Button {
                toggle(task)
            } label: {
                Label(task.done ? "Снять отметку" : "Выполнить",
                      systemImage: task.done ? "arrow.uturn.backward" : "checkmark.circle")
            }
            Button {
                editingTask = task
            } label: {
                Label("Изменить", systemImage: "pencil")
            }
            Button {
                archive(task)
            } label: {
                Label("В архив", systemImage: "archivebox.fill")
            }
            Button(role: .destructive) {
                delete(task)
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private func taskMeta(_ task: TaskItem) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                Circle().fill(priorityColor(task.priority)).frame(width: 7, height: 7)
                Text(theme.label(priorityTitle(task.priority)))
                    .font(theme.bodyFont(11, weight: .semibold))
                    .tracking(theme.labelTracking)
                    .foregroundStyle(theme.muted)
            }
            if let due = task.dueDate {
                HStack(spacing: 3) {
                    Image(systemName: isOverdue(task) ? "exclamationmark.circle.fill"
                                                      : "calendar.badge.clock")
                        .font(.system(size: 11, weight: .bold))
                    Text(theme.label(dueText(due, done: task.done)))
                        .font(theme.bodyFont(11, weight: .bold))
                        .tracking(theme.labelTracking)
                }
                .foregroundStyle(isOverdue(task) ? theme.errorColor
                                                 : (theme.isNothing ? theme.muted : theme.primary))
            }
            if task.repeatKind != 0 {
                HStack(spacing: 3) {
                    Image(systemName: "repeat")
                        .font(.system(size: 11, weight: .bold))
                    Text(theme.label(task.repeatKind == 1 ? "ежедневно" : "еженедельно"))
                        .font(theme.bodyFont(11, weight: .semibold))
                        .tracking(theme.labelTracking)
                }
                .foregroundStyle(theme.muted)
            }
        }
        if !task.tags.isEmpty {
            HStack(spacing: 6) {
                ForEach(task.tags, id: \.self) { tag in
                    Text("#\(tag)")
                        .font(theme.bodyFont(11, weight: .bold))
                        .foregroundStyle(theme.isNothing ? theme.text
                                                         : theme.onSecondaryContainer)
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(
                            Capsule().fill(theme.isNothing ? theme.surface2
                                                           : theme.secondaryContainer)
                        )
                        .overlay(
                            Capsule().stroke(theme.outlineVariant,
                                             lineWidth: theme.isNothing ? 1 : 0)
                        )
                }
            }
        }
    }

    private func taskFill(_ task: TaskItem) -> Color {
        if theme.isNothing { return theme.surface }
        if task.done { return theme.surfaceContainerLow }
        switch task.priority {
        case 2: return theme.primaryContainer.opacity(0.55)
        case 0: return theme.surfaceContainerLow
        default: return theme.surfaceContainer
        }
    }
    private func priorityShape(_ priority: Int) -> ExpressiveShapeKind {
        switch priority {
        case 2: return .flower
        case 0: return .pill
        default: return .cookie
        }
    }
    private func priorityIcon(_ priority: Int) -> String {
        switch priority {
        case 2: return "arrow.up"
        case 0: return "arrow.down"
        default: return "minus"
        }
    }
    private func priorityTitle(_ priority: Int) -> String {
        switch priority {
        case 2: return "Высокий"
        case 0: return "Низкий"
        default: return "Обычный"
        }
    }
    private func priorityColor(_ priority: Int) -> Color {
        if theme.isNothing { return priority == 2 ? theme.red : theme.faint }
        switch priority {
        case 2: return theme.errorColor
        case 0: return theme.tertiary
        default: return theme.primary
        }
    }
    private func isOverdue(_ task: TaskItem) -> Bool {
        guard !task.done, let due = task.dueDate else { return false }
        return due < Date()
    }
    private func dueText(_ due: Date, done: Bool) -> String {
        let cal = Calendar.current
        let time = DateFormatter()
        time.locale = Locale(identifier: "ru_RU")
        time.dateFormat = "HH:mm"
        if !done && due < Date() && !cal.isDateInToday(due) {
            let day = DateFormatter()
            day.locale = Locale(identifier: "ru_RU")
            day.dateFormat = "d MMM"
            return "просрочено · \(day.string(from: due))"
        }
        if cal.isDateInToday(due) {
            return (due < Date() && !done ? "сегодня, просрочено " : "сегодня ")
                + time.string(from: due)
        }
        if cal.isDateInTomorrow(due) { return "завтра " + time.string(from: due) }
        let day = DateFormatter()
        day.locale = Locale(identifier: "ru_RU")
        day.dateFormat = "d MMMM, HH:mm"
        return day.string(from: due)
    }

    // MARK: Priority matrix (Eisenhower 2x2)

    private func isUrgent(_ task: TaskItem) -> Bool {
        guard let due = task.dueDate else { return false }
        return due <= Date().addingTimeInterval(24 * 3600)
    }
    private func quadrantTasks(important: Bool, urgent: Bool) -> [TaskItem] {
        searchedTasks
            .filter { !$0.done }
            .filter { ($0.priority == 2) == important && isUrgent($0) == urgent }
            .sorted { $0.priority > $1.priority }
    }

    private var matrixRow: some View {
        plainRow {
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(theme: theme, title: "Матрица приоритетов",
                             icon: "square.grid.2x2.fill")
                Text("Срочно — срок в ближайшие сутки. Важно — высокий приоритет. Нажми на задачу, чтобы изменить.")
                    .font(theme.bodyFont(13))
                    .foregroundStyle(theme.muted)
                HStack(alignment: .top, spacing: 10) {
                    quadrant(title: "Сделать сейчас", subtitle: "Срочно и важно",
                              icon: "flame.fill",
                              fill: theme.isNothing ? theme.surface
                                                    : theme.primaryContainer.opacity(0.6),
                              tasks: quadrantTasks(important: true, urgent: true))
                    quadrant(title: "Запланировать", subtitle: "Важно, не срочно",
                              icon: "calendar",
                              fill: theme.isNothing ? theme.surface
                                                    : theme.secondaryContainer.opacity(0.6),
                              tasks: quadrantTasks(important: true, urgent: false))
                }
                HStack(alignment: .top, spacing: 10) {
                    quadrant(title: "Быстро закрыть", subtitle: "Срочно, не важно",
                              icon: "bolt.fill",
                              fill: theme.isNothing ? theme.surface
                                                    : theme.tertiaryContainer.opacity(0.6),
                              tasks: quadrantTasks(important: false, urgent: true))
                    quadrant(title: "Потом", subtitle: "Не срочно и не важно",
                              icon: "moon.fill",
                              fill: theme.isNothing ? theme.surface
                                                    : theme.surfaceContainerLow,
                              tasks: quadrantTasks(important: false, urgent: false))
                }
            }
        }
    }

    private func quadrant(title: String, subtitle: String, icon: String,
                          fill: Color, tasks: [TaskItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(theme.label(title))
                        .font(theme.bodyFont(13, weight: .bold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.text)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(theme.bodyFont(11))
                        .foregroundStyle(theme.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Text("\(tasks.count)")
                    .font(theme.bodyFont(13, weight: .heavy))
                    .foregroundStyle(theme.muted)
            }
            if tasks.isEmpty {
                Text("Пусто")
                    .font(theme.bodyFont(13))
                    .foregroundStyle(theme.muted)
                    .padding(.vertical, 8)
            } else {
                ForEach(tasks) { task in
                    HStack(alignment: .top, spacing: 8) {
                        Button {
                            toggle(task)
                        } label: {
                            Image(systemName: "circle")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(theme.muted)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Выполнить \(task.title)")
                        Button {
                            editingTask = task
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.title)
                                    .font(theme.bodyFont(13, weight: .semibold))
                                    .foregroundStyle(theme.text)
                                    .lineLimit(3)
                                    .multilineTextAlignment(.leading)
                                if let due = task.dueDate {
                                    Text(theme.label(dueText(due, done: false)))
                                        .font(theme.bodyFont(10, weight: .bold))
                                        .tracking(theme.labelTracking)
                                        .foregroundStyle(isOverdue(task)
                                                         ? theme.errorColor : theme.muted)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 18 : 26, style: .continuous)
                .fill(fill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.isNothing ? 18 : 26, style: .continuous)
                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
        )
    }

    // MARK: Archive

    @ViewBuilder
    private var archiveRow: some View {
        if !archivedTasks.isEmpty {
            plainRow {
                Button {
                    morphHaptic(enabled: haptics, style: .light)
                    withAnimation { showArchive.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "archivebox.fill")
                            .font(.system(size: 14, weight: .bold))
                        Text(theme.label("Архив · \(archivedTasks.count)"))
                            .font(theme.bodyFont(14, weight: .bold))
                            .tracking(theme.labelTracking)
                        Spacer()
                        Image(systemName: showArchive ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(theme.muted)
                    .padding(.horizontal, 16)
                    .frame(height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24,
                                         style: .continuous)
                            .fill(theme.isNothing ? theme.surface2
                                                  : theme.surfaceContainerHigh)
                    )
                }
                .buttonStyle(.plain)
            }
            if showArchive {
                ForEach(archivedTasks) { task in
                    plainRow {
                        MorphCard(theme: theme, radius: theme.isNothing ? 18 : 28,
                                  fill: theme.isNothing ? theme.surface
                                                        : theme.surfaceContainerLow,
                                  padding: 14) {
                            HStack(spacing: 12) {
                                Image(systemName: "archivebox")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(theme.muted)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(task.title)
                                        .font(theme.bodyFont(15, weight: .semibold))
                                        .foregroundStyle(theme.muted)
                                        .strikethrough(task.done)
                                        .lineLimit(2)
                                    Text(theme.label(priorityTitle(task.priority) + " приоритет"))
                                        .font(theme.bodyFont(11, weight: .semibold))
                                        .tracking(theme.labelTracking)
                                        .foregroundStyle(theme.muted)
                                }
                                Spacer()
                                Button {
                                    unarchive(task)
                                } label: {
                                    Image(systemName: "arrow.uturn.backward.circle.fill")
                                        .font(.system(size: 22, weight: .semibold))
                                        .foregroundStyle(theme.isNothing ? theme.text
                                                                         : theme.primary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Вернуть из архива")
                                Button {
                                    delete(task)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(theme.errorColor)
                                        .frame(width: 36, height: 36)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Удалить из архива")
                            }
                        }
                    }
                    .swipeActions(edge: .leading, allowsFullSwipe: true) {
                        Button {
                            unarchive(task)
                        } label: {
                            Label("Вернуть", systemImage: "arrow.uturn.backward")
                        }
                        .tint(theme.isNothing ? theme.red : theme.primary)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            delete(task)
                        } label: {
                            Label("Удалить", systemImage: "trash")
                        }
                    }
                }
            }
        }
    }

    // MARK: Templates strip

    private var templatesRow: some View {
        plainRow {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionTitle(theme: theme, title: "Шаблоны", icon: "square.grid.2x2.fill")
                    Button {
                        showTemplates = true
                    } label: {
                        Text(theme.label("Все"))
                            .font(theme.bodyFont(13, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.isNothing ? theme.text : theme.primary)
                    }
                    .buttonStyle(.plain)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(taskTemplates) { template in
                            templateCard(template)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func templateCard(_ template: TaskTemplate) -> some View {
        let added = addedTemplates.contains(template.title)
        return Button {
            addTemplate(template)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ShapeBadge(theme: theme,
                               kind: habitShapes[template.title.count % habitShapes.count],
                               icon: template.icon,
                               fill: theme.isNothing ? theme.surface2
                                                     : theme.tertiaryContainer,
                               fg: theme.isNothing ? theme.red
                                                   : theme.onTertiaryContainer,
                               size: 44)
                    Spacer()
                    Image(systemName: added ? "checkmark.circle.fill" : "plus.circle.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(added
                                         ? (theme.isNothing ? theme.red : theme.primary)
                                         : theme.muted)
                }
                Text(template.title)
                    .font(theme.bodyFont(14, weight: .bold))
                    .foregroundStyle(theme.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(template.subtitle)
                    .font(theme.bodyFont(11, weight: .medium))
                    .foregroundStyle(theme.muted)
                    .lineLimit(1)
            }
            .padding(14)
            .frame(width: 164, height: 138, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: theme.isNothing ? 18 : 28, style: .continuous)
                    .fill(theme.isNothing ? theme.surface : theme.surfaceContainer)
            )
            .overlay(
                RoundedRectangle(cornerRadius: theme.isNothing ? 18 : 28, style: .continuous)
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Добавить шаблон \(template.title)")
    }

    // MARK: Habits

    private var habitsHeaderRow: some View {
        plainRow {
            HStack(spacing: 10) {
                SectionTitle(theme: theme, title: "Привычки", icon: "repeat.circle.fill")
                CircleIconButton(theme: theme, icon: "plus", filled: true,
                                 haptics: haptics) { addingHabit = true }
            }
        }
    }

    @ViewBuilder
    private var habitRows: some View {
        if store.habits.isEmpty {
            plainRow {
                MorphCard(theme: theme) {
                    EmptyState(theme: theme, icon: "repeat",
                               title: "Привычек пока нет",
                               subtitle: "Нажми плюс: выбери цель на неделю, цвет и время напоминания.")
                }
            }
        } else {
            ForEach(store.habits) { habit in
                plainRow { habitCard(habit) }
                    .swipeActions(edge: .leading, allowsFullSwipe: false) {
                        Button {
                            toggleFreeze(habit)
                        } label: {
                            Label(habit.isFrozen(on: Date()) ? "Разморозить" : "Заморозить",
                                  systemImage: "snowflake")
                        }
                        .tint(theme.isNothing ? theme.muted : theme.tertiary)
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            deleteHabit(habit)
                        } label: {
                            Label("Удалить", systemImage: "trash")
                        }
                        Button {
                            editingHabit = habit
                        } label: {
                            Label("Изменить", systemImage: "pencil")
                        }
                        .tint(theme.isNothing ? theme.muted : theme.secondary)
                    }
            }
        }
    }

    private func toggleFreeze(_ habit: Habit) {
        morphHaptic(enabled: haptics, style: .light)
        withAnimation { store.toggleHabitFreezeToday(habit) }
    }
    private func deleteHabit(_ habit: Habit) {
        morphHaptic(enabled: haptics, style: .light)
        TaskNotify.cancelHabit(id: habit.id)
        withAnimation { store.deleteHabit(habit) }
    }
    private func toggleHabit(_ habit: Habit) {
        morphHaptic(enabled: haptics)
        let wasDone = habit.isDone(on: Date())
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            store.toggleHabitToday(habit)
        }
        if !wasDone { morphHapticSuccess(enabled: haptics) }
    }

    private func habitWeekCount(_ habit: Habit) -> Int {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var count = 0
        for offset in 0..<7 {
            if let day = cal.date(byAdding: .day, value: -offset, to: today),
               habit.isDone(on: day) {
                count += 1
            }
        }
        return count
    }

    private func habitCard(_ habit: Habit) -> some View {
        let doneToday = habit.isDone(on: Date())
        let frozenToday = habit.isFrozen(on: Date())
        let tint = habitColor(theme: theme, index: habit.colorIndex)
        let goal = max(1, habit.weeklyGoal)
        let weekCount = habitWeekCount(habit)
        return MorphCard(theme: theme, radius: theme.isNothing ? 20 : 32, fill: theme.isNothing ? theme.surface : theme.surfaceContainer, padding: 16) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    Button {
                        toggleHabit(habit)
                    } label: {
                        ZStack {
                            ShapeBadge(theme: theme,
                                       kind: habitShapes[min(max(habit.colorIndex, 0),
                                                             habitShapes.count - 1)],
                                       icon: doneToday ? "checkmark"
                                                       : (frozenToday ? "snowflake" : "plus"),
                                       fill: doneToday ? tint
                                                       : (theme.isNothing ? theme.surface2
                                                                          : theme.surfaceContainerHighest),
                                       fg: doneToday ? Color.black.opacity(0.75)
                                                     : (frozenToday ? tint : theme.muted),
                                       size: 50)
                            if theme.isNothing && doneToday {
                                Circle().stroke(theme.text, lineWidth: 2)
                                    .frame(width: 54, height: 54)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(doneToday ? "Снять отметку за сегодня"
                                                  : "Отметить сегодня")

                    VStack(alignment: .leading, spacing: 4) {
                        Text(habit.title)
                            .font(theme.bodyFont(16, weight: .bold))
                            .foregroundStyle(theme.text)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        HStack(spacing: 8) {
                            if !habit.category.isEmpty {
                                Text(theme.label(habit.category))
                                    .font(theme.bodyFont(11, weight: .bold))
                                    .tracking(theme.labelTracking)
                                    .foregroundStyle(theme.isNothing ? theme.text
                                                                     : theme.onSecondaryContainer)
                                    .padding(.horizontal, 9)
                                    .frame(height: 24)
                                    .background(
                                        Capsule().fill(theme.isNothing ? theme.surface2
                                                                       : theme.secondaryContainer)
                                    )
                            }
                            if habit.reminderHour >= 0 {
                                HStack(spacing: 3) {
                                    Image(systemName: "bell.fill")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(theme.label(String(format: "%02d:00",
                                                            habit.reminderHour)))
                                        .font(theme.bodyFont(11, weight: .bold))
                                        .tracking(theme.labelTracking)
                                }
                                .foregroundStyle(theme.muted)
                            }
                            if frozenToday {
                                HStack(spacing: 3) {
                                    Image(systemName: "snowflake")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(theme.label("заморожено"))
                                        .font(theme.bodyFont(11, weight: .bold))
                                        .tracking(theme.labelTracking)
                                }
                                .foregroundStyle(tint)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                    VStack(spacing: 2) {
                        HStack(spacing: 3) {
                            Image(systemName: "flame.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(theme.isNothing ? theme.red : tint)
                            Text("\(habit.streak)")
                                .font(theme.titleFont(19))
                                .foregroundStyle(theme.text)
                        }
                        Text(theme.label("серия"))
                            .font(theme.bodyFont(10, weight: .semibold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                }

                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(theme.label("Цель недели: \(weekCount) из \(goal)"))
                            .font(theme.bodyFont(12, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                        Spacer()
                        Text(theme.label("рекорд \(habit.bestStreak) дн. · всего \(habit.days.count)"))
                            .font(theme.bodyFont(11, weight: .semibold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                    WavyProgress(theme: theme,
                                 progress: Double(min(weekCount, goal)) / Double(goal),
                                 color: tint, height: 13)
                }

                heatmap(habit, tint: tint)

                HStack(spacing: 8) {
                    habitActionButton(icon: frozenToday ? "snowflake.slash" : "snowflake",
                                      title: frozenToday ? "Разморозить" : "Заморозить сегодня") {
                        toggleFreeze(habit)
                    }
                    habitActionButton(icon: "pencil", title: "Изменить") {
                        editingHabit = habit
                    }
                    Spacer()
                    Button {
                        deleteHabit(habit)
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.muted)
                            .frame(width: 40, height: 40)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Удалить привычку")
                }
            }
        }
        .contextMenu {
            Button {
                toggleHabit(habit)
            } label: {
                Label(doneToday ? "Снять отметку" : "Отметить сегодня",
                      systemImage: "checkmark.circle")
            }
            Button {
                toggleFreeze(habit)
            } label: {
                Label(frozenToday ? "Разморозить сегодня" : "Заморозить сегодня",
                      systemImage: "snowflake")
            }
            Button {
                editingHabit = habit
            } label: {
                Label("Изменить", systemImage: "pencil")
            }
            Button(role: .destructive) {
                deleteHabit(habit)
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }

    private func habitActionButton(icon: String, title: String,
                                   action: @escaping () -> Void) -> some View {
        Button {
            morphHaptic(enabled: haptics, style: .light)
            action()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
                Text(theme.label(title))
                    .font(theme.bodyFont(12, weight: .bold))
                    .tracking(theme.labelTracking)
                    .lineLimit(1)
            }
            .foregroundStyle(theme.text)
            .padding(.horizontal, 13)
            .frame(height: 38)
            .background(
                Capsule().fill(theme.isNothing ? theme.surface2
                                               : theme.surfaceContainerHigh)
            )
            .overlay(Capsule().stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0))
        }
        .buttonStyle(.plain)
    }

    /// Last 10 weeks: columns are weeks, rows are days (oldest top-left).
    private func heatmap(_ habit: Habit, tint: Color) -> some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -69, to: today) ?? today
        return VStack(alignment: .leading, spacing: 7) {
            Text(theme.label("Последние 10 недель"))
                .font(theme.bodyFont(11, weight: .bold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
            HStack(alignment: .top, spacing: 4) {
                ForEach(0..<10, id: \.self) { week in
                    VStack(spacing: 4) {
                        ForEach(0..<7, id: \.self) { weekday in
                            let day = cal.date(byAdding: .day,
                                               value: week * 7 + weekday,
                                               to: start) ?? start
                            heatCell(habit: habit, day: day, tint: tint,
                                     isToday: cal.isDateInToday(day))
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            HStack(spacing: 14) {
                legendDot(color: tint, title: "выполнено")
                legendDot(color: theme.faint, title: "пропуск")
                HStack(spacing: 5) {
                    Image(systemName: "snowflake")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(tint)
                    Text(theme.label("заморозка"))
                        .font(theme.bodyFont(10, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.muted)
                }
            }
        }
    }

    private func legendDot(color: Color, title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(color)
                .frame(width: 11, height: 11)
            Text(theme.label(title))
                .font(theme.bodyFont(10, weight: .semibold))
                .tracking(theme.labelTracking)
                .foregroundStyle(theme.muted)
        }
    }

    private func heatCell(habit: Habit, day: Date, tint: Color,
                          isToday: Bool) -> some View {
        let done = habit.isDone(on: day)
        let frozen = habit.isFrozen(on: day)
        return ZStack {
            RoundedRectangle(cornerRadius: theme.isNothing ? 3 : 6, style: .continuous)
                .fill(done ? tint
                           : (frozen ? tint.opacity(0.22) : theme.faint.opacity(0.55)))
                .aspectRatio(1, contentMode: .fit)
            if frozen && !done {
                Image(systemName: "snowflake")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(tint)
            }
            if isToday {
                RoundedRectangle(cornerRadius: theme.isNothing ? 3 : 6, style: .continuous)
                    .stroke(theme.text, lineWidth: 1.6)
                    .aspectRatio(1, contentMode: .fit)
            }
        }
    }
}

// MARK: - Task form (add / edit)

fileprivate struct TaskFormSheet: View {
    let theme: MorphTheme
    let prefs: Prefs
    let existing: TaskItem?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var priority: Int
    @State private var tagsText: String
    @State private var hasDue: Bool
    @State private var dueDate: Date
    @State private var repeatKind: Int
    @State private var noteText: String
    @State private var confirmDelete: Bool = false

    init(theme: MorphTheme, prefs: Prefs, existing: TaskItem?, prefillTitle: String) {
        self.theme = theme
        self.prefs = prefs
        self.existing = existing
        _title = State(initialValue: existing?.title ?? prefillTitle)
        _priority = State(initialValue: existing?.priority ?? 1)
        _tagsText = State(initialValue: (existing?.tags ?? []).joined(separator: ", "))
        _hasDue = State(initialValue: existing?.dueDate != nil)
        _dueDate = State(initialValue: existing?.dueDate
                         ?? Date().addingTimeInterval(3600))
        _repeatKind = State(initialValue: existing?.repeatKind ?? 0)
        _noteText = State(initialValue: existing?.note ?? "")
    }

    private var haptics: Bool { prefs.haptics.wrappedValue }
    private var parsedTags: [String] {
        var result: [String] = []
        for raw in tagsText.split(separator: ",") {
            var tag = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if tag.hasPrefix("#") { tag = String(tag.dropFirst()) }
            tag = tag.trimmingCharacters(in: .whitespaces)
            if !tag.isEmpty && !result.contains(tag) { result.append(tag) }
        }
        return result
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        ScreenTitle(theme: theme,
                                    title: existing == nil ? "Новая задача" : "Задача")
                        CircleIconButton(theme: theme, icon: "xmark",
                                         haptics: haptics) { dismiss() }
                    }

                    MorphCard(theme: theme, radius: theme.bigRadius,
                              fill: theme.isNothing ? theme.surface
                                                    : theme.surfaceContainer) {
                        VStack(alignment: .leading, spacing: 16) {
                            TextField("Что нужно сделать?", text: $title, axis: .vertical)
                                .font(theme.titleFont(21))
                                .foregroundStyle(theme.text)
                                .lineLimit(1...3)
                            Divider().background(theme.outlineVariant)
                            VStack(alignment: .leading, spacing: 9) {
                                SectionTitle(theme: theme, title: "Приоритет",
                                             icon: "arrow.up.arrow.down")
                                ConnectedButtonGroup(
                                    theme: theme,
                                    items: [(icon: "arrow.down", title: "Низкий"),
                                            (icon: "minus", title: "Обычный"),
                                            (icon: "arrow.up", title: "Высокий")],
                                    selection: $priority, haptics: haptics)
                            }
                            VStack(alignment: .leading, spacing: 9) {
                                SectionTitle(theme: theme, title: "Теги", icon: "tag.fill")
                                TextField("работа, дом, срочно", text: $tagsText)
                                    .font(theme.bodyFont(15))
                                    .foregroundStyle(theme.text)
                                    .autocorrectionDisabled(true)
                                    .padding(.horizontal, 14)
                                    .frame(height: 48)
                                    .background(fieldBackground)
                                if !parsedTags.isEmpty {
                                    HStack(spacing: 6) {
                                        ForEach(parsedTags, id: \.self) { tag in
                                            Text("#\(tag)")
                                                .font(theme.bodyFont(12, weight: .bold))
                                                .foregroundStyle(
                                                    theme.isNothing
                                                        ? theme.text
                                                        : theme.onSecondaryContainer)
                                                .padding(.horizontal, 10)
                                                .frame(height: 26)
                                                .background(
                                                    Capsule().fill(
                                                        theme.isNothing
                                                            ? theme.surface2
                                                            : theme.secondaryContainer))
                                        }
                                    }
                                }
                            }
                        }
                    }

                    MorphCard(theme: theme, radius: theme.bigRadius,
                              fill: theme.isNothing ? theme.surface
                                                    : theme.surfaceContainer) {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 12) {
                                ShapeBadge(theme: theme, kind: .arch,
                                           icon: "calendar.badge.clock",
                                           fill: theme.isNothing ? theme.surface2
                                                                 : theme.primaryContainer,
                                           fg: theme.isNothing ? theme.red
                                                               : theme.onPrimaryContainer,
                                           size: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(theme.label("Срок и напоминание"))
                                        .font(theme.bodyFont(15, weight: .bold))
                                        .tracking(theme.labelTracking)
                                        .foregroundStyle(theme.text)
                                    Text("Пришлём уведомление точно в срок")
                                        .font(theme.bodyFont(12))
                                        .foregroundStyle(theme.muted)
                                }
                                Spacer()
                                MorphSwitch(theme: theme, isOn: $hasDue,
                                            icon: "bell.fill")
                            }
                            if hasDue {
                                DatePicker("Срок", selection: $dueDate,
                                           displayedComponents: [.date, .hourAndMinute])
                                    .font(theme.bodyFont(15, weight: .semibold))
                                    .foregroundStyle(theme.text)
                                    .tint(theme.isNothing ? theme.red : theme.primary)
                                    .environment(\.locale, Locale(identifier: "ru_RU"))
                                HStack(spacing: 8) {
                                    quickDueChip(title: "Через час", hours: 1)
                                    quickDueChip(title: "Вечером", hours: nil)
                                    quickDueChip(title: "Завтра", hours: 24)
                                }
                            }
                            VStack(alignment: .leading, spacing: 9) {
                                SectionTitle(theme: theme, title: "Повтор", icon: "repeat")
                                SegmentedControl(theme: theme,
                                                 options: ["Нет", "Ежедневно", "Еженедельно"],
                                                 selection: $repeatKind, haptics: haptics)
                                if repeatKind != 0 {
                                    Text("Когда отметишь задачу выполненной, MORPH сам создаст следующую"
                                         + (hasDue ? " со сдвинутым сроком."
                                            : (repeatKind == 2 ? " через неделю."
                                                               : " на завтра.")))
                                        .font(theme.bodyFont(12))
                                        .foregroundStyle(theme.muted)
                                }
                            }
                        }
                    }

                    MorphCard(theme: theme, radius: theme.bigRadius,
                              fill: theme.isNothing ? theme.surface
                                                    : theme.surfaceContainer) {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle(theme: theme, title: "Заметка к задаче",
                                         icon: "note.text")
                            TextEditor(text: $noteText)
                                .font(theme.bodyFont(15))
                                .foregroundStyle(theme.text)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 84)
                                .overlay(alignment: .topLeading) {
                                    if noteText.isEmpty {
                                        Text("Детали, ссылки, список покупок…")
                                            .font(theme.bodyFont(15))
                                            .foregroundStyle(theme.muted)
                                            .padding(.top, 8)
                                            .padding(.leading, 5)
                                            .allowsHitTesting(false)
                                    }
                                }
                        }
                    }

                    PrimaryButton(theme: theme,
                                  title: existing == nil ? "Добавить задачу" : "Сохранить",
                                  icon: "checkmark", haptics: haptics) { save() }

                    if let task = existing {
                        HStack(spacing: 10) {
                            PrimaryButton(theme: theme,
                                          title: task.archived ? "Из архива" : "В архив",
                                          icon: "archivebox.fill", filled: false,
                                          haptics: haptics) { toggleArchive(task) }
                            PrimaryButton(theme: theme, title: "Удалить", icon: "trash",
                                          filled: false, haptics: haptics) {
                                confirmDelete = true
                            }
                        }
                    }
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .confirmationDialog("Удалить эту задачу?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                if let task = existing {
                    TaskNotify.cancelTask(id: task.id)
                    store.deleteTask(task)
                }
                dismiss()
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24, style: .continuous)
            .fill(theme.isNothing ? theme.surface2 : theme.surfaceContainerHigh)
    }

    private func quickDueChip(title: String, hours: Int?) -> some View {
        MorphChip(theme: theme, title: title, selected: false, haptics: haptics) {
            hasDue = true
            if let hours = hours {
                dueDate = Date().addingTimeInterval(Double(hours) * 3600)
            } else {
                let cal = Calendar.current
                var evening = cal.date(bySettingHour: 20, minute: 0, second: 0,
                                       of: Date()) ?? Date()
                if evening <= Date() {
                    evening = cal.date(byAdding: .day, value: 1, to: evening) ?? evening
                }
                dueDate = evening
            }
        }
    }

    private func save() {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { dismiss(); return }
        let due: Date? = hasDue ? dueDate : nil
        if var task = existing {
            task.title = clean
            task.priority = priority
            task.tags = parsedTags
            task.dueDate = due
            task.repeatKind = repeatKind
            task.note = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
            store.updateTask(task)
            if let due = due, !task.done, !task.archived {
                TaskNotify.scheduleTask(id: task.id, title: clean, date: due)
            } else {
                TaskNotify.cancelTask(id: task.id)
            }
        } else {
            let before = Set(store.tasks.map { $0.id })
            store.addTaskFull(title: clean, priority: priority, tags: parsedTags,
                              dueDate: due, repeatKind: repeatKind,
                              note: noteText.trimmingCharacters(
                                in: .whitespacesAndNewlines))
            if let due = due,
               let created = store.tasks.first(where: { !before.contains($0.id) }) {
                TaskNotify.scheduleTask(id: created.id, title: clean, date: due)
            }
        }
        morphHapticSuccess(enabled: haptics)
        dismiss()
    }

    private func toggleArchive(_ task: TaskItem) {
        if task.archived {
            var copy = task
            copy.archived = false
            store.updateTask(copy)
            if !copy.done, let due = copy.dueDate {
                TaskNotify.scheduleTask(id: copy.id, title: copy.title, date: due)
            }
        } else {
            TaskNotify.cancelTask(id: task.id)
            store.archiveTask(task)
        }
        dismiss()
    }
}

// MARK: - Habit form (add / edit)

fileprivate struct HabitFormSheet: View {
    let theme: MorphTheme
    let prefs: Prefs
    let existing: Habit?
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var weeklyGoal: Double
    @State private var colorIndex: Int
    @State private var category: String
    @State private var hasReminder: Bool
    @State private var reminderHour: Int
    @State private var confirmDelete: Bool = false

    init(theme: MorphTheme, prefs: Prefs, existing: Habit?) {
        self.theme = theme
        self.prefs = prefs
        self.existing = existing
        _title = State(initialValue: existing?.title ?? "")
        _weeklyGoal = State(initialValue: Double(max(1, existing?.weeklyGoal ?? 5)))
        _colorIndex = State(initialValue: existing?.colorIndex ?? 0)
        _category = State(initialValue: existing?.category ?? "Здоровье")
        _hasReminder = State(initialValue: (existing?.reminderHour ?? -1) >= 0)
        _reminderHour = State(initialValue: max(0, existing?.reminderHour ?? 9))
    }

    private var haptics: Bool { prefs.haptics.wrappedValue }
    private var tint: Color { habitColor(theme: theme, index: colorIndex) }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        ScreenTitle(theme: theme,
                                    title: existing == nil ? "Новая привычка" : "Привычка")
                        CircleIconButton(theme: theme, icon: "xmark",
                                         haptics: haptics) { dismiss() }
                    }

                    MorphCard(theme: theme, radius: theme.bigRadius,
                              fill: theme.isNothing ? theme.surface
                                                    : theme.surfaceContainer) {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 12) {
                                ShapeBadge(theme: theme,
                                           kind: habitShapes[min(max(colorIndex, 0),
                                                                 habitShapes.count - 1)],
                                           icon: "repeat", fill: tint,
                                           fg: Color.black.opacity(0.75), size: 52)
                                TextField("Название привычки", text: $title, axis: .vertical)
                                    .font(theme.titleFont(20))
                                    .foregroundStyle(theme.text)
                                    .lineLimit(1...2)
                            }
                            VStack(alignment: .leading, spacing: 10) {
                                SectionTitle(theme: theme, title: "Цвет и форма",
                                             icon: "paintpalette.fill")
                                HStack(spacing: 10) {
                                    ForEach(0..<8, id: \.self) { index in
                                        Button {
                                            morphHapticSelection(enabled: haptics)
                                            withAnimation { colorIndex = index }
                                        } label: {
                                            ZStack {
                                                ExpressiveShape(kind: habitShapes[index])
                                                    .fill(habitColor(theme: theme, index: index))
                                                    .frame(width: colorIndex == index ? 42 : 34,
                                                           height: colorIndex == index ? 42 : 34)
                                                if colorIndex == index {
                                                    Image(systemName: "checkmark")
                                                        .font(.system(size: 14, weight: .heavy))
                                                        .foregroundStyle(Color.black.opacity(0.75))
                                                }
                                            }
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 46)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Цвет \(index + 1)")
                                    }
                                }
                            }
                            VStack(alignment: .leading, spacing: 10) {
                                SectionTitle(theme: theme, title: "Категория",
                                             icon: "square.grid.2x2.fill")
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104),
                                                             spacing: 8)],
                                          alignment: .leading, spacing: 8) {
                                    ForEach(habitCategories, id: \.self) { name in
                                        MorphChip(theme: theme, title: name,
                                                  selected: category == name,
                                                  haptics: haptics) {
                                            category = name
                                        }
                                    }
                                }
                            }
                        }
                    }

                    MorphCard(theme: theme, radius: theme.bigRadius,
                              fill: theme.isNothing ? theme.surface
                                                    : theme.surfaceContainer) {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                SectionTitle(theme: theme, title: "Цель на неделю",
                                             icon: "target")
                                Text("\(Int(weeklyGoal.rounded())) из 7 дней")
                                    .font(theme.bodyFont(15, weight: .heavy))
                                    .foregroundStyle(theme.isNothing ? theme.red : tint)
                            }
                            MorphSlider(theme: theme, value: $weeklyGoal,
                                        range: 1...7, step: 1)
                            HStack(spacing: 12) {
                                ShapeBadge(theme: theme, kind: .semicircle,
                                           icon: "bell.fill",
                                           fill: theme.isNothing ? theme.surface2
                                                                 : theme.primaryContainer,
                                           fg: theme.isNothing ? theme.red
                                                               : theme.onPrimaryContainer,
                                           size: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(theme.label("Ежедневное напоминание"))
                                        .font(theme.bodyFont(15, weight: .bold))
                                        .tracking(theme.labelTracking)
                                        .foregroundStyle(theme.text)
                                    Text(hasReminder
                                         ? "Каждый день в \(String(format: "%02d:00", reminderHour))"
                                         : "Выключено")
                                        .font(theme.bodyFont(12))
                                        .foregroundStyle(theme.muted)
                                }
                                Spacer()
                                MorphSwitch(theme: theme, isOn: $hasReminder,
                                            icon: "bell.fill")
                            }
                            if hasReminder {
                                Stepper(value: $reminderHour, in: 0...23) {
                                    Text(theme.label("Час: \(String(format: "%02d:00", reminderHour))"))
                                        .font(theme.bodyFont(15, weight: .semibold))
                                        .tracking(theme.labelTracking)
                                        .foregroundStyle(theme.text)
                                }
                                .tint(theme.isNothing ? theme.red : theme.primary)
                            }
                            if let habit = existing {
                                HStack(spacing: 12) {
                                    ShapeBadge(theme: theme, kind: .diamond,
                                               icon: "snowflake",
                                               fill: theme.isNothing ? theme.surface2
                                                                     : theme.tertiaryContainer,
                                               fg: theme.isNothing ? theme.text
                                                                   : theme.onTertiaryContainer,
                                               size: 44)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(theme.label(habit.isFrozen(on: Date())
                                                         ? "Сегодня заморожено"
                                                         : "Заморозка на сегодня"))
                                            .font(theme.bodyFont(15, weight: .bold))
                                            .tracking(theme.labelTracking)
                                            .foregroundStyle(theme.text)
                                        Text("Пропуск без потери серии")
                                            .font(theme.bodyFont(12))
                                            .foregroundStyle(theme.muted)
                                    }
                                    Spacer()
                                    Button {
                                        morphHaptic(enabled: haptics, style: .light)
                                        store.toggleHabitFreezeToday(habit)
                                        dismiss()
                                    } label: {
                                        Text(theme.label(habit.isFrozen(on: Date())
                                                         ? "Снять" : "Заморозить"))
                                            .font(theme.bodyFont(13, weight: .bold))
                                            .tracking(theme.labelTracking)
                                            .foregroundStyle(theme.isNothing ? theme.bg
                                                                             : theme.onPrimary)
                                            .padding(.horizontal, 14)
                                            .frame(height: 40)
                                            .background(
                                                Capsule().fill(theme.isNothing
                                                               ? theme.text : theme.primary))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    PrimaryButton(theme: theme,
                                  title: existing == nil ? "Добавить привычку" : "Сохранить",
                                  icon: "checkmark", haptics: haptics) { save() }

                    if existing != nil {
                        PrimaryButton(theme: theme, title: "Удалить привычку",
                                      icon: "trash", filled: false,
                                      haptics: haptics) { confirmDelete = true }
                    }
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .confirmationDialog("Удалить эту привычку?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                if let habit = existing {
                    TaskNotify.cancelHabit(id: habit.id)
                    store.deleteHabit(habit)
                }
                dismiss()
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private func save() {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { dismiss(); return }
        let goal = min(7, max(1, Int(weeklyGoal.rounded())))
        let hour = hasReminder ? reminderHour : -1
        if var habit = existing {
            habit.title = clean
            habit.weeklyGoal = goal
            habit.colorIndex = colorIndex
            habit.category = category
            habit.reminderHour = hour
            store.updateHabit(habit)
            if hour >= 0 {
                TaskNotify.scheduleHabit(id: habit.id, title: clean, hour: hour)
            } else {
                TaskNotify.cancelHabit(id: habit.id)
            }
        } else {
            let before = Set(store.habits.map { $0.id })
            store.addHabitFull(title: clean, weeklyGoal: goal, colorIndex: colorIndex,
                               category: category, reminderHour: hour)
            if hour >= 0,
               let created = store.habits.first(where: { !before.contains($0.id) }) {
                TaskNotify.scheduleHabit(id: created.id, title: clean, hour: hour)
            }
        }
        morphHapticSuccess(enabled: haptics)
        dismiss()
    }
}

// MARK: - Templates sheet

fileprivate struct TemplatesSheet: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var added: Set<String> = []

    private var haptics: Bool { prefs.haptics.wrappedValue }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        ScreenTitle(theme: theme, title: "Шаблоны",
                                    subtitle: "Одно нажатие — и задача уже в списке")
                        CircleIconButton(theme: theme, icon: "xmark",
                                         haptics: haptics) { dismiss() }
                    }
                    ForEach(taskTemplates) { template in
                        Button {
                            store.addTaskFull(title: template.title,
                                              priority: template.priority,
                                              tags: template.tags, dueDate: nil,
                                              repeatKind: template.repeatKind,
                                              note: template.noteText)
                            added.insert(template.title)
                            morphHapticSuccess(enabled: haptics)
                        } label: {
                            MorphCard(theme: theme, radius: theme.isNothing ? 18 : 28,
                                      fill: theme.isNothing ? theme.surface
                                                            : theme.surfaceContainer,
                                      padding: 14) {
                                HStack(spacing: 12) {
                                    ShapeBadge(
                                        theme: theme,
                                        kind: habitShapes[template.title.count
                                                          % habitShapes.count],
                                        icon: template.icon,
                                        fill: theme.isNothing ? theme.surface2
                                                              : theme.tertiaryContainer,
                                        fg: theme.isNothing ? theme.red
                                                            : theme.onTertiaryContainer,
                                        size: 48)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(template.title)
                                            .font(theme.bodyFont(15, weight: .bold))
                                            .foregroundStyle(theme.text)
                                            .multilineTextAlignment(.leading)
                                        Text(template.subtitle)
                                            .font(theme.bodyFont(12))
                                            .foregroundStyle(theme.muted)
                                    }
                                    Spacer()
                                    Image(systemName: added.contains(template.title)
                                          ? "checkmark.circle.fill" : "plus.circle.fill")
                                        .font(.system(size: 23, weight: .semibold))
                                        .foregroundStyle(added.contains(template.title)
                                                         ? (theme.isNothing ? theme.red
                                                                            : theme.primary)
                                                         : theme.muted)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
    }
}
