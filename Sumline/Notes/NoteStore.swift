import Foundation
import Observation

@MainActor
@Observable
final class NoteStore {
    static let lastOpenedNoteKey = "lastOpenedNote"
    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let selectionDefaults: UserDefaults?
    @ObservationIgnored private let canSave: Bool
    @ObservationIgnored private let onSave: (([Note]) -> Void)?
    var notes: [Note]
    private(set) var folders: [NoteFolder]
    private(set) var manualOrder = false
    var selectedID: UUID? {
        didSet {
            if oldValue != selectedID {
                selectionDefaults?.set(selectedID?.uuidString, forKey: Self.lastOpenedNoteKey)
            }
        }
    }
    var saveError: String?
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    /// The window's undo manager (set by the workspace): every change to notes and folders becomes one ⌘Z step.
    @ObservationIgnored weak var undoManager: UndoManager?
    @ObservationIgnored private var undoBaseline: UndoState?
    @ObservationIgnored private var revertingUndo = false

    private struct UndoState: Equatable {
        var notes: [Note]
        var folders: [NoteFolder]
        var manualOrder: Bool
    }

    nonisolated static var defaultFileURL: URL {
        URL.applicationSupportDirectory.appending(path: "Sumline/notes.json")
    }

    init(fileURL: URL = NoteStore.defaultFileURL, selectionDefaults: UserDefaults? = nil, onSave: (([Note]) -> Void)? = nil) {
        self.fileURL = fileURL
        self.selectionDefaults = selectionDefaults
        self.onSave = onSave
        let loaded = Self.load(from: fileURL)
        let preservesOrder = loaded.archive.manualOrder == true
        manualOrder = preservesOrder
        notes = preservesOrder ? loaded.archive.notes : loaded.archive.notes.sorted { $0.modifiedAt > $1.modifiedAt }
        folders = loaded.archive.folders
        saveError = loaded.error
        canSave = loaded.canSave
        if notes.isEmpty {
            notes = [.starter]
        }
        let lastID = selectionDefaults?.string(forKey: Self.lastOpenedNoteKey).flatMap(UUID.init(uuidString:))
        selectedID = notes.first { $0.id == lastID }?.id ?? notes.first?.id
        if canSave { onSave?(loaded.archive.notes) }
        undoBaseline = undoState
    }

    private var undoState: UndoState { UndoState(notes: notes, folders: folders, manualOrder: manualOrder) }

    /// Called on every save: if notes or folders changed since the last one, ⌘Z puts them back.
    /// Typing is left out (see `updateSelected`): the editor keeps its own undo for the text.
    private func recordUndo() {
        let now = undoState
        defer { undoBaseline = now }
        guard revertingUndo == false, let before = undoBaseline, before != now, let undoManager else { return }
        undoManager.registerUndo(withTarget: self) { $0.revert(to: before) }
    }

    /// Undo and redo: registering while undoing gives the redo step.
    private func revert(to state: UndoState) {
        let current = undoState
        revertingUndo = true
        notes = state.notes
        folders = state.folders
        manualOrder = state.manualOrder
        if let id = selectedID, notes.contains(where: { $0.id == id }) == false { selectedID = notes.first?.id }
        save()
        revertingUndo = false
        undoManager?.registerUndo(withTarget: self) { $0.revert(to: current) }
    }

    var selectedNote: Note? {
        guard let selectedID else { return nil }
        return notes.first { $0.id == selectedID }
    }

    func setPinned(_ pinned: Bool, for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }), notes[index].pinned != pinned else { return }
        notes[index].pinned = pinned
        save()
    }

    func canNameFolder(_ name: String, excluding id: UUID? = nil) -> Bool {
        let name = Self.folderName(name)
        return !name.isEmpty && !folders.contains {
            $0.id != id && $0.name.compare(name, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
    }

    @discardableResult
    func saveFolder(named name: String, id: UUID? = nil) -> UUID? {
        guard canNameFolder(name, excluding: id) else { return nil }
        let folderID = id ?? UUID()
        let name = Self.folderName(name)
        if let id {
            guard let index = folders.firstIndex(where: { $0.id == id }) else { return nil }
            folders[index].name = name
        } else {
            folders.append(NoteFolder(id: folderID, name: name))
        }
        save()
        return folderID
    }

    var orderedFolders: [NoteFolder] {
        manualOrder ? folders : folders.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func setAppearance(_ appearance: SidebarItemAppearance?, for id: UUID) {
        if let index = notes.firstIndex(where: { $0.id == id }) {
            notes[index].appearance = appearance
        } else if let index = folders.firstIndex(where: { $0.id == id }) {
            folders[index].appearance = appearance
        } else {
            return
        }
        save()
    }

    @discardableResult
    func reorderFolder(_ id: UUID, relativeTo target: UUID) -> Bool {
        let ordered = orderedFolders
        guard id != target, let from = ordered.firstIndex(where: { $0.id == id }),
              let to = ordered.firstIndex(where: { $0.id == target }) else { return false }
        folders = ordered
        let moved = folders.remove(at: from)
        folders.insert(moved, at: to)
        manualOrder = true
        save()
        return true
    }

    @discardableResult
    func reorderNote(_ id: UUID, relativeTo target: UUID) -> Bool {
        guard id != target, let from = notes.firstIndex(where: { $0.id == id }),
              let to = notes.firstIndex(where: { $0.id == target }),
              notes[from].pinned == notes[to].pinned else { return false }
        let destination = notes[to]
        let staysInGroup = destination.pinned || notes[from].folderID == destination.folderID
        if !manualOrder { folders = orderedFolders }
        var moved = notes.remove(at: from)
        if !destination.pinned { moved.folderID = destination.folderID }
        notes.insert(moved, at: !staysInGroup && from < to ? to - 1 : to)
        manualOrder = true
        save()
        return true
    }

    /// Puts a note right before or after another one, joining its folder unless both are pinned.
    @discardableResult
    func placeNote(_ id: UUID, relativeTo target: UUID, after: Bool) -> Bool {
        guard id != target, let from = notes.firstIndex(where: { $0.id == id }),
              let to = notes.firstIndex(where: { $0.id == target }),
              notes[from].pinned == notes[to].pinned else { return false }
        let destination = notes[to]
        if !manualOrder { folders = orderedFolders }
        var moved = notes.remove(at: from)
        if !destination.pinned { moved.folderID = destination.folderID }
        let index = notes.firstIndex { $0.id == target } ?? notes.endIndex
        notes.insert(moved, at: after ? index + 1 : index)
        manualOrder = true
        save()
        return true
    }

    @discardableResult
    func placeFolder(_ id: UUID, relativeTo target: UUID, after: Bool) -> Bool {
        var ordered = orderedFolders
        guard id != target, let from = ordered.firstIndex(where: { $0.id == id }),
              ordered.contains(where: { $0.id == target }) else { return false }
        let moved = ordered.remove(at: from)
        let index = ordered.firstIndex { $0.id == target } ?? ordered.endIndex
        ordered.insert(moved, at: after ? index + 1 : index)
        folders = ordered
        manualOrder = true
        save()
        return true
    }

    /// Moves a note to the end of a folder, or of the notes outside any folder.
    @discardableResult
    func appendNote(_ id: UUID, to folderID: UUID?) -> Bool {
        guard let from = notes.firstIndex(where: { $0.id == id }) else { return false }
        if let folderID, !folders.contains(where: { $0.id == folderID }) { return false }
        if !manualOrder { folders = orderedFolders }
        var moved = notes.remove(at: from)
        moved.folderID = folderID
        notes.append(moved)
        manualOrder = true
        save()
        return true
    }

    func moveNote(_ id: UUID, to folderID: UUID?) {
        guard let index = notes.firstIndex(where: { $0.id == id }),
              notes[index].folderID != folderID else { return }
        if let folderID, !folders.contains(where: { $0.id == folderID }) { return }
        notes[index].folderID = folderID
        save()
    }

    func removeFolder(_ id: UUID) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        folders.remove(at: index)
        for index in notes.indices where notes[index].folderID == id { notes[index].folderID = nil }
        save()
    }

    private static func folderName(_ name: String) -> String {
        name.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
    }

    func createNote() {
        let note = Note(id: UUID(), title: "Untitled Calculation", text: "", createdAt: .now, modifiedAt: .now)
        notes.insert(note, at: 0)
        selectedID = note.id
        save()
    }

    func updateSelected(text: String) {
        guard let index = selectedIndex else { return }
        guard notes[index].text != text else { return }
        if let highlights = notes[index].highlights {
            notes[index].highlights = NoteHighlight.remap(highlights, from: notes[index].text, to: text)
        }
        notes[index].text = text
        if notes[index].hasCustomTitle == false {
            notes[index].title = title(for: text)
        }
        notes[index].summary = String(text.prefix(120))
        notes[index].modifiedAt = .now
        // The editor's own undo covers typing; the baseline moves with it so a later ⌘Z here doesn't undo text too.
        undoBaseline = undoState
        scheduleSave()
    }

    func setHighlights(_ highlights: [NoteHighlight], for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let valid = highlights.filter { $0.isValid(in: notes[index].text.utf16.count) }
        notes[index].highlights = valid.isEmpty ? nil : valid
        save()
    }

    func rename(_ id: UUID, to newTitle: String) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let clean = newTitle.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        notes[index].hasCustomTitle = clean.isEmpty == false
        notes[index].title = clean.isEmpty ? title(for: notes[index].text) : clean
        notes[index].modifiedAt = .now
        save()
    }

    func duplicate(_ id: UUID) {
        guard let source = notes.first(where: { $0.id == id }) else { return }
        var copy = source
        copy.id = UUID()
        copy.title = source.title + " copy"
        copy.hasCustomTitle = true
        copy.pinned = false
        copy.createdAt = .now
        copy.modifiedAt = .now
        notes.insert(copy, at: 0)
        selectedID = copy.id
        save()
    }

    /// Returns what was removed so the caller can register an undo with `restore(_:at:)`.
    @discardableResult
    func delete(_ id: UUID) -> (note: Note, index: Int)? {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = notes.remove(at: index)
        if notes.isEmpty {
            notes = [.starter]
        }
        if selectedID == id {
            selectedID = notes[min(index, notes.count - 1)].id
        }
        save()
        return (removed, index)
    }

    func restore(_ note: Note, at index: Int) {
        guard notes.contains(where: { $0.id == note.id }) == false else { return }
        notes.insert(note, at: min(index, notes.count))
        selectedID = note.id
        save()
    }

    func select(_ note: Note) {
        flush()
        selectedID = note.id
    }

    func importText(_ text: String, named name: String) {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let note = Note(
            id: UUID(),
            title: cleanName.isEmpty ? title(for: text) : cleanName,
            text: text,
            createdAt: .now,
            modifiedAt: .now,
            summary: String(text.prefix(120)),
            hasCustomTitle: cleanName.isEmpty == false
        )
        notes.insert(note, at: 0)
        selectedID = note.id
        save()
    }

    func applyMetadata(_ metadata: SumlineNoteMetadata, to id: UUID? = nil) {
        guard let target = id ?? selectedID, let index = notes.firstIndex(where: { $0.id == target }) else { return }
        let title = metadata.title.components(separatedBy: .newlines).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard title.isEmpty == false else { return }
        var seen = Set<String>()
        let tags = metadata.tags.compactMap { raw -> String? in
            let tag = raw.components(separatedBy: .newlines).joined(separator: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard tag.isEmpty == false, seen.insert(tag.lowercased()).inserted else { return nil }
            return tag
        }
        notes[index].title = title
        notes[index].hasCustomTitle = true
        notes[index].summary = metadata.summary.trimmingCharacters(in: .whitespacesAndNewlines)
        notes[index].tags = Array(tags.prefix(5))
        notes[index].modifiedAt = .now
        save()
    }

    /// Puts back a note's title, title flag, summary and tags as they were: the Undo of Title & Tags.
    func restoreMetadata(title: String, hasCustomTitle: Bool, summary: String, tags: [String], for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].title = title
        notes[index].hasCustomTitle = hasCustomTitle
        notes[index].summary = summary
        notes[index].tags = tags
        notes[index].modifiedAt = .now
        save()
    }

    func appendToSelected(_ addition: String) {
        guard let index = selectedIndex else { return }
        notes[index].text += notes[index].text.isEmpty ? addition : "\n\(addition)"
        if notes[index].hasCustomTitle == false {
            notes[index].title = title(for: notes[index].text)
        }
        notes[index].summary = String(notes[index].text.prefix(120))
        notes[index].modifiedAt = .now
        save()
    }

    func createScenario(lines: [String]) {
        guard let source = selectedNote else { return }
        let addition = lines.joined(separator: "\n")
        let text = source.text.isEmpty ? addition : source.text + "\n\n" + addition
        let note = Note(
            id: UUID(),
            title: source.title + " — Scenario",
            text: text,
            createdAt: .now,
            modifiedAt: .now,
            summary: String(text.prefix(120)),
            tags: Array((source.tags + ["scenario"]).reduce(into: [String]()) { result, tag in
                if result.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) == false {
                    result.append(tag)
                }
            }.prefix(5)),
            hasCustomTitle: true
        )
        notes.insert(note, at: 0)
        selectedID = note.id
        save()
    }

    /// Writes any debounced edit now; call before quitting or switching notes.
    func flush() {
        guard pendingSave != nil else { return }
        save()
    }

    private var selectedIndex: Int? {
        notes.firstIndex { $0.id == selectedID }
    }

    private func title(for text: String) -> String {
        let firstMeaningfulLine = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { $0.isEmpty == false }
        guard let firstMeaningfulLine else { return "Untitled Calculation" }
        let candidate = firstMeaningfulLine.hasPrefix("#")
            ? String(firstMeaningfulLine.dropFirst()).trimmingCharacters(in: .whitespaces)
            : String(firstMeaningfulLine.prefix(32))
        return candidate.isEmpty ? "Untitled Calculation" : candidate
    }

    // Typing rewrites the whole notes file; debounce so it happens once per pause, not per keystroke.
    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard Task.isCancelled == false else { return }
            self?.save()
        }
    }

    private func save() {
        pendingSave?.cancel()
        pendingSave = nil
        recordUndo()
        guard canSave else { return }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(Archive(notes: notes, folders: folders, manualOrder: manualOrder ? true : nil))
                .write(to: fileURL, options: .atomic)
            saveError = nil
            onSave?(notes)
        } catch {
            saveError = "Notes could not be saved: \(error.localizedDescription)"
        }
    }

    private struct Archive: Codable {
        var notes: [Note] = []
        var folders: [NoteFolder] = []
        var manualOrder: Bool?
    }

    private static func load(from fileURL: URL) -> (archive: Archive, error: String?, canSave: Bool) {
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return (Archive(), nil, true)
        } catch {
            return (Archive(), String(localized: "The notes file could not be read: \(error.localizedDescription)"), false)
        }
        let decoder = JSONDecoder()
        if let archive = try? decoder.decode(Archive.self, from: data) { return (archive, nil, true) }
        if let notes = try? decoder.decode([Note].self, from: data) { return (Archive(notes: notes), nil, true) }

        let backup = fileURL.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970))-\(UUID()).json")
        do {
            try FileManager.default.moveItem(at: fileURL, to: backup)
            return (Archive(), String(localized: "The notes file could not be read and was moved to \(backup.lastPathComponent)."), true)
        } catch {
            // Preserve the original even if the recovery copy cannot be placed alongside it.
            return (Archive(), String(localized: "The unreadable notes file could not be moved: \(error.localizedDescription)"), false)
        }
    }
}
