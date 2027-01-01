import SwiftUI

struct TasksView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store

    @State private var newTask: String = ""
    @State private var newPriority: Int = 1
    @State private var filter: Int = 0 // 0 все, 1 активные, 2 готово
    @State private var newHabit: String = ""
    @FocusState private var taskFieldFocused: Bool
    @FocusState private var habitFieldFocused: Bool

    private var visibleTasks: [TaskItem] {
        let sorted = store.tasks.sorted { a, b in
            if a.done != b.done { return !a.done }
            if a.priority != b.priority { return a.priority > b.priority }
            return a.created > b.created
        }
        switch filter {
        case 1: return sorted.filter { !$0.done }
        case 2: return sorted.filter { $0.done }
        default: return sorted
        }
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenTitle(theme: theme, title: "Дела",
                                subtitle: "Задачи и привычки на каждый день")
                    addTaskCard
                    filterRow
                    taskList
                    habitsSection
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
    }

    // MARK: Add task

    private var addTaskCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(theme: theme, title: "Новая задача", icon: "plus.circle.fill")
                HStack(spacing: 10) {
                    TextField("Что нужно сделать?", text: $newTask)
                        .font(theme.bodyFont(16))
                        .foregroundStyle(theme.text)
                        .focused($taskFieldFocused)
                        .submitLabel(.done)
                        .onSubmit { addTask() }
                        .padding(.horizontal, 16)
                        .frame(height: 52)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 26, style: .continuous)
                                .fill(theme.surface2)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 26, style: .continuous)
                                .stroke(theme.line, lineWidth: 1)
                        )
                    CircleIconButton(theme: theme, icon: "plus", filled: true,
                                     haptics: prefs.haptics.wrappedValue) {
                        addTask()
                    }
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        priorityChip(0, title: "Низкий", icon: "arrow.down")
                        priorityChip(1, title: "Обычный", icon: "minus")
                        priorityChip(2, title: "Высокий", icon: "arrow.up")
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func priorityChip(_ value: Int, title: String, icon: String) -> some View {
        MorphChip(theme: theme, title: title, icon: icon,
                  selected: newPriority == value,
                  haptics: prefs.haptics.wrappedValue) {
            newPriority = value
        }
    }

    private func addTask() {
        let clean = newTask.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        store.addTask(title: clean, priority: newPriority)
        newTask = ""
        taskFieldFocused = false
        morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
    }

    // MARK: Filters & list

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: 10) {
            MorphChip(theme: theme, title: "Все", selected: filter == 0,
                      haptics: prefs.haptics.wrappedValue) { filter = 0 }
            MorphChip(theme: theme, title: "Активные", selected: filter == 1,
                      haptics: prefs.haptics.wrappedValue) { filter = 1 }
            MorphChip(theme: theme, title: "Готово", selected: filter == 2,
                      haptics: prefs.haptics.wrappedValue) { filter = 2 }
            Spacer()
            if store.tasks.contains(where: { $0.done }) {
                Button {
                    morphHaptic(enabled: prefs.haptics.wrappedValue)
                    withAnimation { store.clearDoneTasks() }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(theme.danger)
                        .frame(width: 42, height: 42)
                        .background(Circle().fill(theme.surface2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Удалить выполненные")
            }
        }
        .padding(.vertical, 2)
        }
    }

    private var taskList: some View {
        VStack(spacing: 12) {
            if visibleTasks.isEmpty {
                MorphCard(theme: theme) {
                    EmptyState(theme: theme, icon: "checkmark.circle",
                               title: filter == 2 ? "Пока ничего не выполнено" : "Список пуст",
                               subtitle: "Добавь задачу выше — она сохранится на устройстве.")
                }
            } else {
                ForEach(visibleTasks) { task in
                    taskRow(task)
                }
            }
        }
    }

    private func taskRow(_ task: TaskItem) -> some View {
        MorphCard(theme: theme, radius: theme.isNothing ? 18 : 28, padding: 14) {
            HStack(spacing: 12) {
                Button {
                    morphHaptic(enabled: prefs.haptics.wrappedValue)
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                        store.toggleTask(task)
                    }
                } label: {
                    ZStack {
                        if theme.isNothing {
                            Circle()
                                .stroke(task.done ? theme.red : theme.faint, lineWidth: 2)
                                .frame(width: 30, height: 30)
                            if task.done {
                                Circle().fill(theme.red).frame(width: 14, height: 14)
                            }
                        } else {
                            BlobShape(phase: Double(task.priority) + 0.7, wobble: 0.13)
                                .fill(task.done ? theme.accent : theme.surface2)
                                .frame(width: 38, height: 38)
                            Image(systemName: task.done ? "checkmark" : "circle")
                                .font(.system(size: 15, weight: .heavy))
                                .foregroundStyle(task.done ? theme.onAccent : theme.muted)
                        }
                    }
                    .frame(width: 42, height: 42)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(task.done ? "Снять отметку" : "Выполнить")

                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                        .font(theme.bodyFont(16, weight: .semibold))
                        .foregroundStyle(task.done ? theme.muted : theme.text)
                        .strikethrough(task.done)
                        .lineLimit(3)
                    HStack(spacing: 6) {
                        Circle().fill(priorityColor(task.priority)).frame(width: 7, height: 7)
                        Text(theme.label(priorityTitle(task.priority)))
                            .font(theme.bodyFont(11, weight: .semibold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                }
                Spacer()
                Button {
                    morphHaptic(enabled: prefs.haptics.wrappedValue, style: .light)
                    withAnimation { store.deleteTask(task) }
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(theme.muted)
                        .frame(width: 40, height: 40)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Удалить задачу")
            }
        }
    }

    private func priorityTitle(_ p: Int) -> String {
        switch p {
        case 2: return "Высокий приоритет"
        case 0: return "Низкий приоритет"
        default: return "Обычный приоритет"
        }
    }
    private func priorityColor(_ p: Int) -> Color {
        if theme.isNothing { return p == 2 ? theme.red : theme.faint }
        switch p {
        case 2: return Color(red: 1.0, green: 0.42, blue: 0.38)
        case 0: return Color(red: 0.40, green: 0.80, blue: 1.0)
        default: return theme.accent
        }
    }

    // MARK: Habits

    private var habitsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(theme: theme, title: "Привычки", icon: "repeat.circle.fill")
            MorphCard(theme: theme, radius: theme.bigRadius) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        TextField("Новая привычка", text: $newHabit)
                            .font(theme.bodyFont(16))
                            .foregroundStyle(theme.text)
                            .focused($habitFieldFocused)
                            .submitLabel(.done)
                            .onSubmit { addHabit() }
                            .padding(.horizontal, 16)
                            .frame(height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 26, style: .continuous)
                                    .fill(theme.surface2)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 26, style: .continuous)
                                    .stroke(theme.line, lineWidth: 1)
                            )
                        CircleIconButton(theme: theme, icon: "plus", filled: true,
                                         haptics: prefs.haptics.wrappedValue) {
                            addHabit()
                        }
                    }
                    if store.habits.isEmpty {
                        EmptyState(theme: theme, icon: "repeat",
                                   title: "Привычек пока нет",
                                   subtitle: "Добавь первую и отмечай её каждый день.")
                    } else {
                        ForEach(store.habits) { habit in
                            habitRow(habit)
                            if habit.id != store.habits.last?.id {
                                Divider().background(theme.line)
                            }
                        }
                    }
                }
            }
        }
    }

    private func addHabit() {
        let clean = newHabit.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        store.addHabit(title: clean)
        newHabit = ""
        habitFieldFocused = false
        morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
    }

    private func habitRow(_ habit: Habit) -> some View {
        let doneToday = habit.isDone(on: Date())
        return HStack(spacing: 12) {
            Button {
                morphHaptic(enabled: prefs.haptics.wrappedValue)
                withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                    store.toggleHabitToday(habit)
                }
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 18, style: .continuous)
                        .fill(doneToday ? (theme.isNothing ? theme.red : theme.accent) : theme.surface2)
                        .frame(width: 46, height: 46)
                    Image(systemName: doneToday ? "checkmark" : "plus")
                        .font(.system(size: 18, weight: .heavy))
                        .foregroundStyle(doneToday ? Color.white : theme.muted)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(doneToday ? "Снять отметку за сегодня" : "Отметить сегодня")

            VStack(alignment: .leading, spacing: 6) {
                Text(habit.title)
                    .font(theme.bodyFont(16, weight: .semibold))
                    .foregroundStyle(theme.text)
                    .lineLimit(2)
                HStack(spacing: 5) {
                    ForEach(lastSevenDays, id: \.self) { day in
                        Circle()
                            .fill(habit.isDone(on: day)
                                  ? (theme.isNothing ? theme.red : theme.accent)
                                  : theme.faint)
                            .frame(width: 9, height: 9)
                    }
                    Text(theme.label("серия \(habit.streak) дн."))
                        .font(theme.bodyFont(11, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.muted)
                        .padding(.leading, 4)
                }
            }
            Spacer()
            Button {
                morphHaptic(enabled: prefs.haptics.wrappedValue, style: .light)
                withAnimation { store.deleteHabit(habit) }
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

    private var lastSevenDays: [Date] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        return (0..<7).reversed().compactMap {
            cal.date(byAdding: .day, value: -$0, to: today)
        }
    }
}
