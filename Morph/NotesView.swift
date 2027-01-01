import SwiftUI

struct NotesView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store

    @State private var search: String = ""
    @State private var editing: Note? = nil

    private var visibleNotes: [Note] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return store.notes }
        return store.notes.filter {
            $0.title.lowercased().contains(q) || $0.body.lowercased().contains(q)
        }
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top) {
                        ScreenTitle(theme: theme, title: "Заметки",
                                    subtitle: "Идеи, мысли и настроение")
                        CircleIconButton(theme: theme, icon: "plus", filled: true,
                                         haptics: prefs.haptics.wrappedValue) {
                            editing = Note()
                        }
                    }
                    searchField
                    if visibleNotes.isEmpty {
                        MorphCard(theme: theme) {
                            EmptyState(theme: theme, icon: "note.text",
                                       title: search.isEmpty ? "Заметок пока нет" : "Ничего не нашлось",
                                       subtitle: search.isEmpty
                                           ? "Нажми плюс и запиши первую мысль."
                                           : "Попробуй другой запрос.")
                        }
                    } else {
                        ForEach(visibleNotes) { note in
                            noteCard(note)
                        }
                    }
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .sheet(item: $editing) { note in
            NoteEditorView(theme: theme, prefs: prefs, note: note)
                .environmentObject(store)
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(theme.muted)
            TextField("Поиск по заметкам", text: $search)
                .font(theme.bodyFont(16))
                .foregroundStyle(theme.text)
                .autocorrectionDisabled(false)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Очистить поиск")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 26, style: .continuous)
                .fill(theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 26, style: .continuous)
                .stroke(theme.line, lineWidth: 1)
        )
    }

    private func noteCard(_ note: Note) -> some View {
        Button {
            morphHaptic(enabled: prefs.haptics.wrappedValue, style: .light)
            editing = note
        } label: {
            MorphCard(theme: theme, radius: theme.isNothing ? 18 : 32, padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        ZStack {
                            if theme.isMaterial {
                                BlobShape(phase: Double(note.mood) * 0.9 + 0.5, wobble: 0.14)
                                    .fill(note.moodColor(theme: theme).opacity(0.22))
                                    .frame(width: 44, height: 44)
                            } else {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(theme.line, lineWidth: 1)
                                    .frame(width: 44, height: 44)
                            }
                            Image(systemName: Note.moods[min(max(note.mood, 0), Note.moods.count - 1)].icon)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(note.moodColor(theme: theme))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.title.isEmpty ? "Без названия" : note.title)
                                .font(theme.bodyFont(17, weight: .bold))
                                .foregroundStyle(theme.text)
                                .lineLimit(1)
                            Text(theme.label(dateText(note.updated)))
                                .font(theme.bodyFont(11, weight: .semibold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.muted)
                        }
                        Spacer()
                        if theme.isNothing {
                            Circle().fill(theme.red).frame(width: 7, height: 7)
                        } else {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(theme.muted)
                        }
                    }
                    if !note.body.isEmpty {
                        Text(note.body)
                            .font(theme.bodyFont(14))
                            .foregroundStyle(theme.muted)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func dateText(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        if Calendar.current.isDateInToday(date) {
            f.dateFormat = "'Сегодня,' HH:mm"
        } else {
            f.dateFormat = "d MMMM, HH:mm"
        }
        return f.string(from: date)
    }
}

// MARK: - Editor

struct NoteEditorView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Note
    @State private var confirmDelete: Bool = false

    init(theme: MorphTheme, prefs: Prefs, note: Note) {
        self.theme = theme
        self.prefs = prefs
        _draft = State(initialValue: note)
    }

    private var isExisting: Bool {
        store.notes.contains { $0.id == draft.id }
    }
    private var isEmpty: Bool {
        draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && draft.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ZStack {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        ScreenTitle(theme: theme,
                                    title: isExisting ? "Заметка" : "Новая заметка")
                        CircleIconButton(theme: theme, icon: "xmark",
                                         haptics: prefs.haptics.wrappedValue) {
                            dismiss()
                        }
                    }

                    MorphCard(theme: theme, radius: theme.bigRadius) {
                        VStack(alignment: .leading, spacing: 14) {
                            TextField("Заголовок", text: $draft.title)
                                .font(theme.titleFont(22))
                                .foregroundStyle(theme.text)
                            Divider().background(theme.line)
                            TextEditor(text: $draft.body)
                                .font(theme.bodyFont(16))
                                .foregroundStyle(theme.text)
                                .scrollContentBackground(.hidden)
                                .frame(minHeight: 180)
                                .overlay(alignment: .topLeading) {
                                    if draft.body.isEmpty {
                                        Text("Напиши что-нибудь…")
                                            .font(theme.bodyFont(16))
                                            .foregroundStyle(theme.muted)
                                            .padding(.top, 8)
                                            .padding(.leading, 5)
                                            .allowsHitTesting(false)
                                    }
                                }
                        }
                    }

                    MorphCard(theme: theme) {
                        VStack(alignment: .leading, spacing: 14) {
                            SectionTitle(theme: theme, title: "Настроение", icon: "face.smiling.fill")
                            HStack(spacing: 10) {
                                ForEach(0..<Note.moods.count, id: \.self) { index in
                                    moodButton(index)
                                }
                            }
                            Text(theme.label(Note.moods[min(max(draft.mood, 0), Note.moods.count - 1)].title))
                                .font(theme.bodyFont(13, weight: .semibold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.muted)
                        }
                    }

                    PrimaryButton(theme: theme, title: "Сохранить", icon: "checkmark",
                                  haptics: prefs.haptics.wrappedValue) {
                        guard !isEmpty else { dismiss(); return }
                        store.upsertNote(draft)
                        morphHapticSuccess(enabled: prefs.haptics.wrappedValue)
                        dismiss()
                    }

                    if isExisting {
                        PrimaryButton(theme: theme, title: "Удалить заметку", icon: "trash",
                                      filled: false,
                                      haptics: prefs.haptics.wrappedValue) {
                            confirmDelete = true
                        }
                    }
                    Spacer(minLength: 12)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .confirmationDialog("Удалить эту заметку?",
                            isPresented: $confirmDelete,
                            titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                store.deleteNote(draft)
                dismiss()
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private func moodButton(_ index: Int) -> some View {
        let selected = draft.mood == index
        let probe = Note(mood: index)
        return Button {
            morphHapticSelection(enabled: prefs.haptics.wrappedValue)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                draft.mood = index
            }
        } label: {
            ZStack {
                if theme.isMaterial {
                    BlobShape(phase: Double(index) * 0.9 + 0.5, wobble: 0.14)
                        .fill(selected
                              ? probe.moodColor(theme: theme)
                              : probe.moodColor(theme: theme).opacity(0.18))
                        .frame(width: 48, height: 48)
                } else {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(selected ? theme.text : theme.surface2)
                        .frame(width: 48, height: 48)
                }
                Image(systemName: Note.moods[index].icon)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(selected
                                     ? (theme.isNothing ? theme.bg : Color.black.opacity(0.75))
                                     : probe.moodColor(theme: theme))
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Note.moods[index].title)
    }
}
