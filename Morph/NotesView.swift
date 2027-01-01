import SwiftUI
import AVFoundation

// MARK: - Note colours (colorIndex 0 = default surface, 1...6 = tonal tints)

fileprivate func noteFill(theme: MorphTheme, index: Int) -> Color {
    if theme.isNothing {
        switch index {
        case 1: return theme.surface2
        case 2: return theme.red.opacity(0.16)
        default: return theme.surface
        }
    }
    switch index {
    case 1: return theme.primaryContainer.opacity(0.65)
    case 2: return theme.secondaryContainer.opacity(0.75)
    case 3: return theme.tertiaryContainer.opacity(0.75)
    case 4: return Color(red: 1.00, green: 0.72, blue: 0.22).opacity(theme.dark ? 0.28 : 0.32)
    case 5: return Color(red: 1.00, green: 0.50, blue: 0.60).opacity(theme.dark ? 0.28 : 0.30)
    case 6: return Color(red: 0.35, green: 0.90, blue: 0.60).opacity(theme.dark ? 0.26 : 0.30)
    default: return theme.surfaceContainer
    }
}

fileprivate func noteSwatch(theme: MorphTheme, index: Int) -> Color {
    if theme.isNothing {
        switch index {
        case 1: return theme.muted
        case 2: return theme.red
        default: return theme.surface2
        }
    }
    switch index {
    case 1: return theme.primary
    case 2: return theme.secondary
    case 3: return theme.tertiary
    case 4: return Color(red: 1.00, green: 0.72, blue: 0.22)
    case 5: return Color(red: 1.00, green: 0.50, blue: 0.60)
    case 6: return Color(red: 0.35, green: 0.90, blue: 0.60)
    default: return theme.surfaceContainerHighest
    }
}

fileprivate let moodShapes: [ExpressiveShapeKind] = [
    .flower, .clover, .diamond, .arch, .bun, .cookie,
]

fileprivate func parseTags(_ text: String) -> [String] {
    var result: [String] = []
    for raw in text.split(separator: ",") {
        var tag = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if tag.hasPrefix("#") { tag = String(tag.dropFirst()) }
        tag = tag.trimmingCharacters(in: .whitespaces)
        if !tag.isEmpty && !result.contains(tag) { result.append(tag) }
    }
    return result
}

fileprivate func wordCount(of text: String) -> Int {
    text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
}

fileprivate func noteShareText(_ note: Note) -> String {
    var parts: [String] = []
    if !note.title.isEmpty { parts.append(note.title) }
    if !note.body.isEmpty { parts.append(note.body) }
    if !note.checklist.isEmpty {
        let lines = note.checklist.map { item in
            (item.done ? "☑ " : "☐ ") + item.title
        }
        parts.append(lines.joined(separator: "\n"))
    }
    if !note.tags.isEmpty {
        parts.append(note.tags.map { "#\($0)" }.joined(separator: " "))
    }
    return parts.joined(separator: "\n\n")
}

// MARK: - Drawing renderer (strokes are flattened x,y pairs, normalised 0...1)

fileprivate struct DrawingStrokesView: View {
    let strokes: [[Double]]
    let color: Color
    var lineWidth: CGFloat = 3

    var body: some View {
        Canvas { ctx, canvasSize in
            for stroke in strokes {
                let points = stride(from: 0, to: stroke.count - 1, by: 2).map { i in
                    CGPoint(x: CGFloat(min(max(stroke[i], 0), 1)) * canvasSize.width,
                            y: CGFloat(min(max(stroke[i + 1], 0), 1)) * canvasSize.height)
                }
                guard let first = points.first else { continue }
                if points.count == 1 {
                    let rect = CGRect(x: first.x - lineWidth / 2,
                                      y: first.y - lineWidth / 2,
                                      width: lineWidth, height: lineWidth)
                    ctx.fill(Path(ellipseIn: rect), with: .color(color))
                } else {
                    var path = Path()
                    path.move(to: first)
                    for point in points.dropFirst() { path.addLine(to: point) }
                    ctx.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: lineWidth,
                                                  lineCap: .round, lineJoin: .round))
                }
            }
        }
    }
}

// MARK: - Voice memo recorder / player

fileprivate final class VoiceMemoController: NSObject, ObservableObject,
                                           AVAudioPlayerDelegate {
    @Published var isRecording: Bool = false
    @Published var isPlaying: Bool = false
    @Published var elapsed: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var errorText: String = ""

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var timer: Timer?

    static func fileURL(for name: String) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory,
                                            in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs.appendingPathComponent(name)
    }

    func startRecording(completion: @escaping (String?) -> Void) {
        errorText = ""
        AVAudioApplication.shared.requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self = self else { completion(nil); return }
                guard granted else {
                    self.errorText = "Нет доступа к микрофону. Разреши его в "
                        + "Настройки → MORPH → Микрофон, и попробуй ещё раз."
                    completion(nil)
                    return
                }
                completion(self.beginRecording())
            }
        }
    }

    private func beginRecording() -> String? {
        stopPlayback()
        let name = "voice-\(UUID().uuidString).m4a"
        let url = VoiceMemoController.fileURL(for: name)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default,
                                    options: [.defaultToSpeaker])
            try session.setActive(true)
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
            ]
            let newRecorder = try AVAudioRecorder(url: url, settings: settings)
            newRecorder.prepareToRecord()
            guard newRecorder.record() else {
                errorText = "Не удалось начать запись. Попробуй ещё раз."
                return nil
            }
            recorder = newRecorder
            isRecording = true
            elapsed = 0
            duration = 0
            startTimer()
            return name
        } catch {
            errorText = "Не удалось начать запись: \(error.localizedDescription)"
            return nil
        }
    }

    func stopRecording() {
        recorder?.stop()
        recorder = nil
        isRecording = false
        stopTimer()
        try? AVAudioSession.sharedInstance().setActive(false)
    }

    func togglePlayback(fileName: String) {
        if isPlaying {
            stopPlayback()
            return
        }
        guard !fileName.isEmpty else { return }
        errorText = ""
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            let newPlayer = try AVAudioPlayer(
                contentsOf: VoiceMemoController.fileURL(for: fileName))
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            duration = newPlayer.duration
            elapsed = 0
            guard newPlayer.play() else {
                errorText = "Не удалось воспроизвести запись."
                return
            }
            player = newPlayer
            isPlaying = true
            startTimer()
        } catch {
            errorText = "Запись не нашлась или повреждена."
        }
    }

    func stopPlayback() {
        player?.stop()
        player = nil
        isPlaying = false
        if !isRecording { stopTimer() }
    }

    func deleteFile(_ name: String) {
        stopPlayback()
        guard !name.isEmpty else { return }
        try? FileManager.default.removeItem(
            at: VoiceMemoController.fileURL(for: name))
        elapsed = 0
        duration = 0
    }

    func shutdown() {
        if isRecording { stopRecording() }
        stopPlayback()
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) {
            [weak self] _ in
            guard let self = self else { return }
            if self.isRecording, let active = self.recorder {
                self.elapsed = active.currentTime
            } else if self.isPlaying, let active = self.player {
                self.elapsed = active.currentTime
            }
        }
    }
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.isPlaying = false
            self?.elapsed = 0
            self?.stopTimer()
        }
    }
}

// MARK: - Notes screen

struct NotesView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store

    @State private var search: String = ""
    @State private var folderFilter: String = "" // "" все, "__none__" без папки
    @State private var tagFilter: String = ""
    @State private var sortMode: Int = 0         // 0 дата, 1 название, 2 настроение
    @State private var gridMode: Bool = true
    @State private var editing: Note? = nil

    private var haptics: Bool { prefs.haptics.wrappedValue }

    private var allFolders: [String] {
        var seen: [String] = []
        for note in store.notes where !note.folder.isEmpty {
            if !seen.contains(note.folder) { seen.append(note.folder) }
        }
        return seen.sorted()
    }
    private var allTags: [String] {
        var seen: [String] = []
        for note in store.notes {
            for tag in note.tags where !seen.contains(tag) { seen.append(tag) }
        }
        return seen.sorted()
    }
    private var hasUnfiled: Bool { store.notes.contains { $0.folder.isEmpty } }

    private var visibleNotes: [Note] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = store.notes.filter { note in
            if folderFilter == "__none__" && !note.folder.isEmpty { return false }
            if !folderFilter.isEmpty && folderFilter != "__none__"
                && note.folder != folderFilter { return false }
            if !tagFilter.isEmpty && !note.tags.contains(tagFilter) { return false }
            if query.isEmpty { return true }
            return note.title.lowercased().contains(query)
                || note.body.lowercased().contains(query)
                || note.folder.lowercased().contains(query)
                || note.tags.contains { $0.lowercased().contains(query) }
                || note.checklist.contains { $0.title.lowercased().contains(query) }
        }
        return filtered.sorted { a, b in
            if a.pinned != b.pinned { return a.pinned }
            switch sortMode {
            case 1:
                let ta = a.title.isEmpty ? "яяя" : a.title.lowercased()
                let tb = b.title.isEmpty ? "яяя" : b.title.lowercased()
                return ta < tb
            case 2:
                if a.mood != b.mood { return a.mood < b.mood }
                return a.updated > b.updated
            default:
                return a.updated > b.updated
            }
        }
    }
    private var pinnedNotes: [Note] { visibleNotes.filter { $0.pinned } }
    private var otherNotes: [Note] { visibleNotes.filter { !$0.pinned } }
    private var totalWords: Int {
        store.notes.reduce(0) { $0 + wordCount(of: $1.title) + wordCount(of: $1.body) }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    statsRow
                    SearchPill(theme: theme, text: $search,
                               placeholder: "Поиск по тексту, тегам, папкам и спискам")
                    if !allFolders.isEmpty || hasUnfiled { folderRow }
                    if !allTags.isEmpty { tagRow }
                    SegmentedControl(theme: theme,
                                     options: ["По дате", "По названию", "По настроению"],
                                     selection: $sortMode, haptics: haptics)
                    if visibleNotes.isEmpty {
                        MorphCard(theme: theme) {
                            EmptyState(theme: theme, icon: "note.text",
                                       title: emptyTitle,
                                       subtitle: "Нажми плюс внизу: обычная заметка, список дел, рисунок или голосовая.")
                        }
                    } else {
                        if !pinnedNotes.isEmpty {
                            SectionTitle(theme: theme, title: "Закреплённые",
                                         icon: "pin.fill")
                            notesLayout(pinnedNotes)
                        }
                        if !otherNotes.isEmpty {
                            if !pinnedNotes.isEmpty {
                                SectionTitle(theme: theme, title: "Все заметки",
                                             icon: "note.text")
                            }
                            notesLayout(otherNotes)
                        }
                    }
                    Spacer(minLength: 96)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }

            FABMenu(theme: theme, icon: "plus",
                    items: [(icon: "note.text", title: "Заметка"),
                            (icon: "checklist", title: "Список дел"),
                            (icon: "scribble.variable", title: "Рисунок"),
                            (icon: "mic.fill", title: "Голосовая")],
                    haptics: haptics) { index in
                var draft = Note()
                switch index {
                case 1:
                    draft.checklist = [CheckItem(title: "", done: false)]
                case 2:
                    draft.drawingStrokes = [[]]
                case 3:
                    draft.title = "Голосовая заметка"
                default:
                    break
                }
                editing = draft
            }
            .padding(.trailing, 18)
            .padding(.bottom, 18)
        }
        .sheet(item: $editing) { note in
            NoteEditorView(theme: theme, prefs: prefs, note: note)
                .environmentObject(store)
        }
    }

    private var emptyTitle: String {
        if !search.isEmpty { return "Ничего не нашлось" }
        if !tagFilter.isEmpty { return "Нет заметок с тегом #\(tagFilter)" }
        if !folderFilter.isEmpty { return "В этой папке пусто" }
        return "Заметок пока нет"
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            ScreenTitle(theme: theme, title: "Заметки",
                        subtitle: "Идеи, списки, рисунки и голос")
            Button {
                morphHaptic(enabled: haptics, style: .light)
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                    gridMode.toggle()
                }
            } label: {
                Image(systemName: gridMode ? "list.bullet" : "square.grid.2x2.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(theme.text)
                    .frame(width: 48, height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24,
                                         style: .continuous)
                            .fill(theme.isNothing ? theme.surface2
                                                  : theme.surfaceContainerHigh)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24,
                                         style: .continuous)
                            .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(gridMode ? "Показать списком" : "Показать сеткой")
            CircleIconButton(theme: theme, icon: "plus", filled: true,
                             haptics: haptics) { editing = Note() }
        }
    }

    private var statsRow: some View {
        HStack(alignment: .top, spacing: 10) {
            StatCard(theme: theme, icon: "note.text", title: "Заметок",
                     value: "\(store.notes.count)", subtitle: "всего", kind: .cookie)
            StatCard(theme: theme, icon: "pin.fill", title: "Закреплено",
                     value: "\(store.notes.filter { $0.pinned }.count)",
                     subtitle: "наверху", kind: .clover)
            StatCard(theme: theme, icon: "textformat.abc", title: "Слов",
                     value: "\(totalWords)", subtitle: "написано", kind: .flower)
        }
    }

    private var folderRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                MorphChip(theme: theme, title: "Все папки", icon: "folder.fill",
                          selected: folderFilter.isEmpty, haptics: haptics) {
                    withAnimation { folderFilter = "" }
                }
                ForEach(allFolders, id: \.self) { folder in
                    MorphChip(theme: theme, title: folder, icon: "folder",
                              selected: folderFilter == folder, haptics: haptics) {
                        withAnimation {
                            folderFilter = (folderFilter == folder ? "" : folder)
                        }
                    }
                }
                if hasUnfiled && !allFolders.isEmpty {
                    MorphChip(theme: theme, title: "Без папки", icon: "tray",
                              selected: folderFilter == "__none__", haptics: haptics) {
                        withAnimation {
                            folderFilter = (folderFilter == "__none__" ? "" : "__none__")
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var tagRow: some View {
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

    @ViewBuilder
    private func notesLayout(_ notes: [Note]) -> some View {
        if gridMode {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12, alignment: .top),
                                GridItem(.flexible(), spacing: 12, alignment: .top)],
                      spacing: 12) {
                ForEach(notes) { note in noteCard(note, compact: true) }
            }
        } else {
            VStack(spacing: 12) {
                ForEach(notes) { note in noteCard(note, compact: false) }
            }
        }
    }

    // MARK: Note actions

    private func duplicate(_ note: Note) {
        morphHaptic(enabled: haptics, style: .light)
        let before = Set(store.notes.map { $0.id })
        store.duplicateNote(note)
        // Give the copy its own voice file so deleting one won't break the other.
        if !note.voiceFile.isEmpty,
           var copy = store.notes.first(where: { !before.contains($0.id) }) {
            let newName = "voice-\(UUID().uuidString).m4a"
            let source = VoiceMemoController.fileURL(for: note.voiceFile)
            let target = VoiceMemoController.fileURL(for: newName)
            if (try? FileManager.default.copyItem(at: source, to: target)) != nil {
                copy.voiceFile = newName
                store.upsertNote(copy)
            }
        }
        morphHapticSuccess(enabled: haptics)
    }

    private func delete(_ note: Note) {
        morphHaptic(enabled: haptics, style: .light)
        withAnimation { store.deleteNote(note) }
    }

    // MARK: Note card

    private func noteCard(_ note: Note, compact: Bool) -> some View {
        let moodIndex = min(max(note.mood, 0), Note.moods.count - 1)
        let realStrokes = note.drawingStrokes.filter { $0.count >= 2 }
        let doneItems = note.checklist.filter { $0.done }.count
        return MorphCard(theme: theme, radius: theme.isNothing ? 18 : 30, fill: noteFill(theme: theme, index: note.colorIndex), padding: 15) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ShapeBadge(theme: theme, kind: moodShapes[moodIndex],
                               icon: Note.moods[moodIndex].icon,
                               fill: theme.isNothing ? theme.surface2
                                                     : note.moodColor(theme: theme).opacity(0.28),
                               fg: note.moodColor(theme: theme), size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(note.title.isEmpty ? "Без названия" : note.title)
                            .font(theme.bodyFont(compact ? 15 : 17, weight: .bold))
                            .foregroundStyle(theme.text)
                            .lineLimit(compact ? 2 : 1)
                            .multilineTextAlignment(.leading)
                        Text(theme.label(dateText(note.updated)))
                            .font(theme.bodyFont(11, weight: .semibold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if note.pinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
                    }
                }

                if !note.body.isEmpty {
                    Text(note.body)
                        .font(theme.bodyFont(13))
                        .foregroundStyle(theme.onSurfaceVariant)
                        .lineLimit(compact ? 4 : 3)
                        .multilineTextAlignment(.leading)
                }

                if !realStrokes.isEmpty {
                    DrawingStrokesView(strokes: realStrokes,
                                       color: theme.isNothing ? theme.text : theme.primary,
                                       lineWidth: 2.4)
                        .frame(height: compact ? 84 : 104)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 20,
                                             style: .continuous)
                                .fill(theme.isNothing ? theme.bg
                                                      : theme.surfaceContainerLowest.opacity(0.65))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: theme.isNothing ? 12 : 20,
                                             style: .continuous)
                                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                        )
                        .allowsHitTesting(false)
                }

                if !note.checklist.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(note.checklist.prefix(compact ? 3 : 4))) { item in
                            HStack(spacing: 7) {
                                Image(systemName: item.done ? "checkmark.circle.fill"
                                                            : "circle")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(item.done
                                                     ? (theme.isNothing ? theme.red
                                                                        : theme.primary)
                                                     : theme.muted)
                                Text(item.title.isEmpty ? "Пункт" : item.title)
                                    .font(theme.bodyFont(13, weight: .medium))
                                    .foregroundStyle(item.done ? theme.muted : theme.text)
                                    .strikethrough(item.done)
                                    .lineLimit(1)
                            }
                        }
                        if note.checklist.count > (compact ? 3 : 4) {
                            Text(theme.label("и ещё \(note.checklist.count - (compact ? 3 : 4))"))
                                .font(theme.bodyFont(11, weight: .semibold))
                                .tracking(theme.labelTracking)
                                .foregroundStyle(theme.muted)
                        }
                        WavyProgress(theme: theme,
                                     progress: note.checklist.isEmpty
                                         ? 0
                                         : Double(doneItems) / Double(note.checklist.count),
                                     color: theme.isNothing ? theme.red : theme.primary,
                                     height: 11)
                        Text(theme.label("выполнено \(doneItems) из \(note.checklist.count)"))
                            .font(theme.bodyFont(11, weight: .semibold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                }

                if !note.voiceFile.isEmpty {
                    HStack(spacing: 7) {
                        Image(systemName: "waveform")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(theme.isNothing ? theme.red : theme.primary)
                        Text(theme.label("Голосовая заметка"))
                            .font(theme.bodyFont(11, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                }

                if !note.folder.isEmpty || !note.tags.isEmpty {
                    HStack(spacing: 6) {
                        if !note.folder.isEmpty {
                            metaChip(icon: "folder.fill", title: note.folder)
                        }
                        ForEach(note.tags.prefix(compact ? 2 : 4), id: \.self) { tag in
                            metaChip(icon: nil, title: "#\(tag)")
                        }
                    }
                }

                Divider().background(theme.outlineVariant)
                HStack(spacing: 6) {
                    Text(theme.label("\(wordCount(of: note.title) + wordCount(of: note.body)) слов"))
                        .font(theme.bodyFont(11, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.muted)
                    Spacer()
                    Button {
                        morphHaptic(enabled: haptics, style: .light)
                        withAnimation { store.togglePinNote(note) }
                    } label: {
                        Image(systemName: note.pinned ? "pin.slash" : "pin")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(theme.muted)
                            .frame(width: 36, height: 32)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(note.pinned ? "Открепить" : "Закрепить")
                    ShareLink(item: noteShareText(note)) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(theme.muted)
                            .frame(width: 36, height: 32)
                    }
                    .accessibilityLabel("Поделиться заметкой")
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                morphHaptic(enabled: haptics, style: .light)
                editing = note
            }
        }
        .contextMenu {
            Button {
                withAnimation { store.togglePinNote(note) }
            } label: {
                Label(note.pinned ? "Открепить" : "Закрепить наверху",
                      systemImage: note.pinned ? "pin.slash" : "pin.fill")
            }
            Button {
                duplicate(note)
            } label: {
                Label("Дублировать", systemImage: "doc.on.doc.fill")
            }
            ShareLink(item: noteShareText(note)) {
                Label("Поделиться", systemImage: "square.and.arrow.up")
            }
            Button(role: .destructive) {
                delete(note)
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }

    private func metaChip(icon: String?, title: String) -> some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon).font(.system(size: 10, weight: .bold))
            }
            Text(title)
                .font(theme.bodyFont(11, weight: .bold))
                .lineLimit(1)
        }
        .foregroundStyle(theme.isNothing ? theme.text : theme.onSecondaryContainer)
        .padding(.horizontal, 9)
        .frame(height: 24)
        .background(
            Capsule().fill(theme.isNothing ? theme.surface2 : theme.secondaryContainer)
        )
        .overlay(Capsule().stroke(theme.outlineVariant,
                                  lineWidth: theme.isNothing ? 1 : 0))
    }

    private func dateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        if Calendar.current.isDateInToday(date) {
            formatter.dateFormat = "'Сегодня,' HH:mm"
        } else if Calendar.current.isDateInYesterday(date) {
            formatter.dateFormat = "'Вчера,' HH:mm"
        } else {
            formatter.dateFormat = "d MMMM, HH:mm"
        }
        return formatter.string(from: date)
    }
}

// MARK: - Editor

struct NoteEditorView: View {
    let theme: MorphTheme
    let prefs: Prefs
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Note
    @State private var tagsText: String
    @State private var confirmDelete: Bool = false
    @State private var newCheckTitle: String = ""
    @State private var showDrawing: Bool
    @State private var currentStroke: [Double] = []
    @StateObject private var voice = VoiceMemoController()

    init(theme: MorphTheme, prefs: Prefs, note: Note) {
        self.theme = theme
        self.prefs = prefs
        _draft = State(initialValue: note)
        _tagsText = State(initialValue: note.tags.joined(separator: ", "))
        _showDrawing = State(initialValue: !note.drawingStrokes.isEmpty)
    }

    private var haptics: Bool { prefs.haptics.wrappedValue }
    private var isExisting: Bool { store.notes.contains { $0.id == draft.id } }
    private var cleanChecklist: [CheckItem] {
        draft.checklist.filter {
            !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
    private var cleanStrokes: [[Double]] {
        draft.drawingStrokes.filter { $0.count >= 2 }
    }
    private var isEmpty: Bool {
        draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && draft.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && cleanChecklist.isEmpty
            && cleanStrokes.isEmpty
            && draft.voiceFile.isEmpty
    }
    private var words: Int { wordCount(of: draft.title) + wordCount(of: draft.body) }
    private var chars: Int { draft.title.count + draft.body.count }
    private var existingFolders: [String] {
        var seen: [String] = []
        for note in store.notes where !note.folder.isEmpty {
            if !seen.contains(note.folder) { seen.append(note.folder) }
        }
        return seen.sorted()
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
                                         haptics: haptics) { dismiss() }
                    }
                    mainCard
                    moodColorCard
                    folderTagsCard
                    checklistCard
                    drawingCard
                    voiceCard
                    shareDuplicateRow
                    PrimaryButton(theme: theme, title: "Сохранить", icon: "checkmark",
                                  haptics: haptics) { save() }
                    if isExisting {
                        PrimaryButton(theme: theme, title: "Удалить заметку",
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
        .onDisappear { voice.shutdown() }
        .confirmationDialog("Удалить эту заметку?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Удалить", role: .destructive) {
                store.deleteNote(draft)
                dismiss()
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private func save() {
        voice.shutdown()
        if isEmpty {
            if isExisting { store.deleteNote(draft) }
            dismiss()
            return
        }
        var copy = draft
        copy.tags = parseTags(tagsText)
        copy.folder = draft.folder.trimmingCharacters(in: .whitespacesAndNewlines)
        copy.checklist = cleanChecklist
        copy.drawingStrokes = cleanStrokes
        store.upsertNote(copy)
        morphHapticSuccess(enabled: haptics)
        dismiss()
    }

    // MARK: Main text

    private var mainCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: noteFill(theme: theme, index: draft.colorIndex)) {
            VStack(alignment: .leading, spacing: 14) {
                TextField("Заголовок", text: $draft.title, axis: .vertical)
                    .font(theme.titleFont(22))
                    .foregroundStyle(theme.text)
                    .lineLimit(1...3)
                Divider().background(theme.outlineVariant)
                TextEditor(text: $draft.body)
                    .font(theme.bodyFont(16))
                    .foregroundStyle(theme.text)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 170)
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
                HStack(spacing: 12) {
                    countLabel(icon: "textformat.abc", text: "\(words) слов")
                    countLabel(icon: "character", text: "\(chars) символов")
                    Spacer()
                    if draft.pinned {
                        countLabel(icon: "pin.fill", text: "закреплена")
                    }
                }
            }
        }
    }

    private func countLabel(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 11, weight: .bold))
            Text(theme.label(text))
                .font(theme.bodyFont(11, weight: .semibold))
                .tracking(theme.labelTracking)
        }
        .foregroundStyle(theme.muted)
    }

    // MARK: Mood / colour / pin

    private var moodColorCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isNothing ? theme.surface : theme.surfaceContainer) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(theme: theme, title: "Настроение",
                                 icon: "face.smiling.fill")
                    HStack(spacing: 8) {
                        ForEach(0..<Note.moods.count, id: \.self) { index in
                            moodButton(index)
                        }
                    }
                    Text(theme.label(Note.moods[min(max(draft.mood, 0),
                                                    Note.moods.count - 1)].title))
                        .font(theme.bodyFont(13, weight: .semibold))
                        .tracking(theme.labelTracking)
                        .foregroundStyle(theme.muted)
                }
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(theme: theme, title: "Цвет заметки",
                                 icon: "paintpalette.fill")
                    HStack(spacing: 10) {
                        ForEach(0..<7, id: \.self) { index in
                            colorButton(index)
                        }
                    }
                }
                HStack(spacing: 12) {
                    ShapeBadge(theme: theme, kind: .squircle, icon: "pin.fill",
                               fill: theme.isNothing ? theme.surface2
                                                     : theme.primaryContainer,
                               fg: theme.isNothing ? theme.red
                                                   : theme.onPrimaryContainer,
                               size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.label("Закрепить наверху"))
                            .font(theme.bodyFont(15, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                        Text("Заметка всегда будет первой в списке")
                            .font(theme.bodyFont(12))
                            .foregroundStyle(theme.muted)
                    }
                    Spacer()
                    MorphSwitch(theme: theme, isOn: $draft.pinned, icon: "pin.fill")
                }
            }
        }
    }

    private func moodButton(_ index: Int) -> some View {
        let selected = draft.mood == index
        let probe = Note(mood: index)
        return Button {
            morphHapticSelection(enabled: haptics)
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                draft.mood = index
            }
        } label: {
            ZStack {
                ExpressiveShape(kind: moodShapes[index])
                    .fill(selected
                          ? probe.moodColor(theme: theme)
                          : probe.moodColor(theme: theme).opacity(theme.isNothing ? 0.14 : 0.20))
                    .frame(width: selected ? 50 : 44, height: selected ? 50 : 44)
                Image(systemName: Note.moods[index].icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(selected
                                     ? (theme.isNothing ? theme.bg
                                                        : Color.black.opacity(0.75))
                                     : probe.moodColor(theme: theme))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Note.moods[index].title)
    }

    private func colorButton(_ index: Int) -> some View {
        let selected = draft.colorIndex == index
        return Button {
            morphHapticSelection(enabled: haptics)
            withAnimation { draft.colorIndex = index }
        } label: {
            ZStack {
                Circle()
                    .fill(noteSwatch(theme: theme, index: index))
                    .frame(width: selected ? 42 : 34, height: selected ? 42 : 34)
                Circle()
                    .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                    .frame(width: selected ? 42 : 34, height: selected ? 42 : 34)
                if selected {
                    Image(systemName: index == 0 ? "slash.circle" : "checkmark")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(theme.isNothing ? theme.bg
                                                         : Color.black.opacity(0.7))
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(index == 0 ? "Без цвета" : "Цвет \(index)")
    }

    // MARK: Folder / tags

    private var folderTagsCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isNothing ? theme.surface : theme.surfaceContainer) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(theme: theme, title: "Папка", icon: "folder.fill")
                    TextField("Например: Работа, Идеи, Дом", text: $draft.folder)
                        .font(theme.bodyFont(15))
                        .foregroundStyle(theme.text)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(fieldBackground)
                    if !existingFolders.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(existingFolders, id: \.self) { folder in
                                    MorphChip(theme: theme, title: folder, icon: "folder",
                                              selected: draft.folder == folder,
                                              haptics: haptics) {
                                        draft.folder = (draft.folder == folder ? "" : folder)
                                    }
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(theme: theme, title: "Теги", icon: "tag.fill")
                    TextField("идея, важно, потом", text: $tagsText)
                        .font(theme.bodyFont(15))
                        .foregroundStyle(theme.text)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(fieldBackground)
                    let parsed = parseTags(tagsText)
                    if !parsed.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(parsed, id: \.self) { tag in
                                Text("#\(tag)")
                                    .font(theme.bodyFont(12, weight: .bold))
                                    .foregroundStyle(theme.isNothing
                                                     ? theme.text
                                                     : theme.onSecondaryContainer)
                                    .padding(.horizontal, 10)
                                    .frame(height: 26)
                                    .background(
                                        Capsule().fill(theme.isNothing
                                                       ? theme.surface2
                                                       : theme.secondaryContainer))
                            }
                        }
                    }
                }
            }
        }
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24, style: .continuous)
            .fill(theme.isNothing ? theme.surface2 : theme.surfaceContainerHigh)
    }

    // MARK: Checklist

    private var checklistCard: some View {
        let doneItems = draft.checklist.filter { $0.done }.count
        return MorphCard(theme: theme, radius: theme.bigRadius,
                         fill: theme.isNothing ? theme.surface : theme.surfaceContainer) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionTitle(theme: theme, title: "Список дел", icon: "checklist")
                    if !draft.checklist.isEmpty {
                        Text(theme.label("\(doneItems) из \(draft.checklist.count)"))
                            .font(theme.bodyFont(12, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.muted)
                    }
                }
                if !draft.checklist.isEmpty {
                    WavyProgress(theme: theme,
                                 progress: Double(doneItems) / Double(draft.checklist.count),
                                 color: theme.isNothing ? theme.red : theme.primary,
                                 height: 12)
                }
                ForEach($draft.checklist) { $item in
                    HStack(spacing: 10) {
                        Button {
                            morphHaptic(enabled: haptics, style: .light)
                            withAnimation { item.done.toggle() }
                        } label: {
                            ZStack {
                                ExpressiveShape(kind: .squircle)
                                    .fill(item.done
                                          ? (theme.isNothing ? theme.red : theme.primary)
                                          : theme.surfaceContainerHighest)
                                    .frame(width: 34, height: 34)
                                Image(systemName: item.done ? "checkmark" : "circle")
                                    .font(.system(size: 13, weight: .heavy))
                                    .foregroundStyle(item.done
                                                     ? (theme.isNothing ? Color.white
                                                                        : theme.onPrimary)
                                                     : theme.muted)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.done ? "Снять отметку" : "Выполнить пункт")
                        TextField("Пункт списка", text: $item.title)
                            .font(theme.bodyFont(15, weight: .medium))
                            .foregroundStyle(item.done ? theme.muted : theme.text)
                            .strikethrough(item.done)
                            .submitLabel(.done)
                        Button {
                            morphHaptic(enabled: haptics, style: .light)
                            withAnimation {
                                draft.checklist.removeAll { $0.id == item.id }
                            }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(theme.muted)
                                .frame(width: 34, height: 34)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Удалить пункт")
                    }
                }
                HStack(spacing: 10) {
                    TextField("Новый пункт", text: $newCheckTitle)
                        .font(theme.bodyFont(15))
                        .foregroundStyle(theme.text)
                        .submitLabel(.done)
                        .onSubmit { addCheckItem() }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(fieldBackground)
                    CircleIconButton(theme: theme, icon: "plus", filled: true,
                                     haptics: haptics) { addCheckItem() }
                }
                if doneItems > 0 {
                    Button {
                        morphHaptic(enabled: haptics, style: .light)
                        withAnimation { draft.checklist.removeAll { $0.done } }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "trash")
                                .font(.system(size: 12, weight: .bold))
                            Text(theme.label("Убрать выполненные (\(doneItems))"))
                                .font(theme.bodyFont(13, weight: .bold))
                                .tracking(theme.labelTracking)
                        }
                        .foregroundStyle(theme.errorColor)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func addCheckItem() {
        let clean = newCheckTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        withAnimation {
            draft.checklist.append(CheckItem(title: clean, done: false))
        }
        newCheckTitle = ""
        morphHaptic(enabled: haptics, style: .light)
    }

    // MARK: Drawing

    private var drawingCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isNothing ? theme.surface : theme.surfaceContainer) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    ShapeBadge(theme: theme, kind: .blob, icon: "scribble.variable",
                               fill: theme.isNothing ? theme.surface2
                                                     : theme.tertiaryContainer,
                               fg: theme.isNothing ? theme.red
                                                   : theme.onTertiaryContainer,
                               size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.label("Рисунок"))
                            .font(theme.bodyFont(15, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                        Text(cleanStrokes.isEmpty
                             ? "Набросок пальцем прямо в заметке"
                             : "Штрихов: \(cleanStrokes.count)")
                            .font(theme.bodyFont(12))
                            .foregroundStyle(theme.muted)
                    }
                    Spacer()
                    MorphSwitch(theme: theme, isOn: $showDrawing,
                                icon: "scribble.variable")
                }
                if showDrawing {
                    GeometryReader { geo in
                        ZStack {
                            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24,
                                             style: .continuous)
                                .fill(theme.isNothing ? theme.bg
                                                      : theme.surfaceContainerLowest)
                            if cleanStrokes.isEmpty && currentStroke.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "hand.draw.fill")
                                        .font(.system(size: 26, weight: .semibold))
                                        .foregroundStyle(theme.muted)
                                    Text("Рисуй здесь пальцем")
                                        .font(theme.bodyFont(13, weight: .semibold))
                                        .foregroundStyle(theme.muted)
                                }
                            }
                            DrawingStrokesView(
                                strokes: cleanStrokes + (currentStroke.isEmpty
                                                         ? [] : [currentStroke]),
                                color: theme.isNothing ? theme.text : theme.primary,
                                lineWidth: 3.2)
                            RoundedRectangle(cornerRadius: theme.isNothing ? 14 : 24,
                                             style: .continuous)
                                .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                        }
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let pointX = min(max(value.location.x / geo.size.width, 0), 1)
                                    let pointY = min(max(value.location.y / geo.size.height, 0), 1)
                                    currentStroke.append(Double(pointX))
                                    currentStroke.append(Double(pointY))
                                }
                                .onEnded { _ in
                                    if currentStroke.count >= 2 {
                                        draft.drawingStrokes.append(currentStroke)
                                    }
                                    currentStroke = []
                                }
                        )
                    }
                    .frame(height: 240)
                    HStack(spacing: 8) {
                        drawingButton(icon: "arrow.uturn.backward",
                                      title: "Отменить штрих",
                                      enabled: !cleanStrokes.isEmpty) {
                            if let lastIndex = draft.drawingStrokes.lastIndex(
                                where: { $0.count >= 2 }) {
                                draft.drawingStrokes.remove(at: lastIndex)
                            }
                        }
                        drawingButton(icon: "trash", title: "Очистить",
                                      enabled: !cleanStrokes.isEmpty) {
                            draft.drawingStrokes = []
                            currentStroke = []
                        }
                        Spacer()
                    }
                }
            }
        }
    }

    private func drawingButton(icon: String, title: String, enabled: Bool,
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
            }
            .foregroundStyle(enabled ? theme.text : theme.muted)
            .padding(.horizontal, 13)
            .frame(height: 38)
            .background(
                Capsule().fill(theme.isNothing ? theme.surface2
                                               : theme.surfaceContainerHigh)
            )
            .overlay(Capsule().stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0))
            .opacity(enabled ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    // MARK: Voice memo

    private var voiceCard: some View {
        MorphCard(theme: theme, radius: theme.bigRadius,
                  fill: theme.isNothing ? theme.surface : theme.surfaceContainer) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    ShapeBadge(theme: theme, kind: .clover, icon: "waveform",
                               fill: voice.isRecording
                                   ? theme.errorColor
                                   : (theme.isNothing ? theme.surface2
                                                      : theme.primaryContainer),
                               fg: voice.isRecording
                                   ? Color.white
                                   : (theme.isNothing ? theme.red
                                                      : theme.onPrimaryContainer),
                               size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.label("Голосовая заметка"))
                            .font(theme.bodyFont(15, weight: .bold))
                            .tracking(theme.labelTracking)
                            .foregroundStyle(theme.text)
                        Text(voiceStatusText)
                            .font(theme.bodyFont(12))
                            .foregroundStyle(theme.muted)
                    }
                    Spacer()
                    if voice.isRecording {
                        Circle().fill(theme.errorColor)
                            .frame(width: 11, height: 11)
                    }
                }

                if voice.isRecording {
                    PrimaryButton(theme: theme,
                                  title: "Остановить запись · \(timeText(voice.elapsed))",
                                  icon: "stop.fill", haptics: haptics) {
                        voice.stopRecording()
                        morphHapticSuccess(enabled: haptics)
                    }
                } else if draft.voiceFile.isEmpty {
                    PrimaryButton(theme: theme, title: "Записать голос", icon: "mic.fill",
                                  haptics: haptics) { startRecording() }
                } else {
                    HStack(spacing: 10) {
                        PrimaryButton(theme: theme,
                                      title: voice.isPlaying
                                          ? "Пауза · \(timeText(voice.elapsed))"
                                          : "Слушать"
                                            + (voice.duration > 0
                                               ? " · \(timeText(voice.duration))" : ""),
                                      icon: voice.isPlaying ? "pause.fill" : "play.fill",
                                      haptics: haptics) {
                            voice.togglePlayback(fileName: draft.voiceFile)
                        }
                        CircleIconButton(theme: theme, icon: "mic.fill",
                                         haptics: haptics) { startRecording() }
                        CircleIconButton(theme: theme, icon: "trash",
                                         haptics: haptics) {
                            voice.deleteFile(draft.voiceFile)
                            draft.voiceFile = ""
                        }
                    }
                    Text("Кнопка микрофона перезапишет запись, корзина удалит её.")
                        .font(theme.bodyFont(12))
                        .foregroundStyle(theme.muted)
                }

                if !voice.errorText.isEmpty {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(theme.errorColor)
                        Text(voice.errorText)
                            .font(theme.bodyFont(13, weight: .medium))
                            .foregroundStyle(theme.errorColor)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
        }
    }

    private var voiceStatusText: String {
        if voice.isRecording { return "Идёт запись… \(timeText(voice.elapsed))" }
        if voice.isPlaying { return "Воспроизведение · \(timeText(voice.elapsed))" }
        if draft.voiceFile.isEmpty { return "Запиши мысль голосом, файл останется на устройстве" }
        return "Запись сохранена в заметке"
    }

    private func timeText(_ interval: TimeInterval) -> String {
        let total = Int(interval.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func startRecording() {
        let previousFile = draft.voiceFile
        let draftBinding = $draft
        let controller = voice
        controller.startRecording { newName in
            guard let newName = newName else { return }
            if !previousFile.isEmpty && previousFile != newName {
                controller.deleteFile(previousFile)
            }
            draftBinding.wrappedValue.voiceFile = newName
        }
    }

    // MARK: Share / duplicate

    private var shareDuplicateRow: some View {
        HStack(spacing: 10) {
            ShareLink(item: shareTextForDraft) {
                HStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .bold))
                    Text(theme.label("Поделиться"))
                        .font(theme.bodyFont(15, weight: .bold))
                        .tracking(theme.labelTracking)
                }
                .foregroundStyle(theme.text)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26,
                                     style: .continuous)
                        .fill(theme.isNothing ? theme.surface2
                                              : theme.surfaceContainerHigh)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26,
                                     style: .continuous)
                        .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                )
            }
            if isExisting {
                Button {
                    duplicateCurrent()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.on.doc.fill")
                            .font(.system(size: 15, weight: .bold))
                        Text(theme.label("Дублировать"))
                            .font(theme.bodyFont(15, weight: .bold))
                            .tracking(theme.labelTracking)
                    }
                    .foregroundStyle(theme.text)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26,
                                         style: .continuous)
                            .fill(theme.isNothing ? theme.surface2
                                                  : theme.surfaceContainerHigh)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.isNothing ? 16 : 26,
                                         style: .continuous)
                            .stroke(theme.outlineVariant, lineWidth: theme.isNothing ? 1 : 0)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var shareTextForDraft: String {
        var copy = draft
        copy.tags = parseTags(tagsText)
        copy.checklist = cleanChecklist
        let text = noteShareText(copy)
        return text.isEmpty ? "Заметка из MORPH" : text
    }

    private func duplicateCurrent() {
        var copy = draft
        copy.tags = parseTags(tagsText)
        copy.checklist = cleanChecklist
        copy.drawingStrokes = cleanStrokes
        store.upsertNote(copy)
        let before = Set(store.notes.map { $0.id })
        store.duplicateNote(copy)
        if !copy.voiceFile.isEmpty,
           var duplicated = store.notes.first(where: { !before.contains($0.id) }) {
            let newName = "voice-\(UUID().uuidString).m4a"
            let source = VoiceMemoController.fileURL(for: copy.voiceFile)
            let target = VoiceMemoController.fileURL(for: newName)
            if (try? FileManager.default.copyItem(at: source, to: target)) != nil {
                duplicated.voiceFile = newName
                store.upsertNote(duplicated)
            }
        }
        morphHapticSuccess(enabled: haptics)
        dismiss()
    }
}
