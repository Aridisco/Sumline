import SwiftUI

/// Native selection and keyboard navigation come from `List(.sidebar)`; the ground is the flat Sumline surface, not glass.
struct NotesSidebarView: View {
    let store: NoteStore
    let onRename: (Note) -> Void
    let onDelete: (Note) -> Void
    @State private var query = ""
    @State private var selectedTag: String?
    @State private var editingFolder = false
    @State private var folderToRename: NoteFolder?
    @State private var folderToRemove: NoteFolder?
    @State private var folderName = ""
    @Environment(CurrencyRateStore.self) private var rates

    var body: some View {
        let matches = filteredNotes
        let folders = store.folders.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        let folderIDs = Set(folders.map(\.id))
        let unpinned = matches.filter { !$0.pinned }
        let groups = Dictionary(grouping: unpinned, by: \.folderID)
        let pinned = matches.filter(\.pinned)
        List(selection: selection) {
            if !pinned.isEmpty {
                Section("Pinned") { noteRows(pinned, folders: folders) }
            }
            Section("Notes") {
                noteRows(unpinned.filter { $0.folderID.map(folderIDs.contains) != true }, folders: folders)
            }
            ForEach(folders) { folder in
                let notes = groups[folder.id, default: []]
                if !notes.isEmpty {
                    Section {
                        noteRows(notes, folders: folders)
                    } header: {
                        folderHeader(folder)
                    }
                } else if !isFiltering {
                    folderHeader(folder)
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(SumlineAppearance.sidebar)
        .overlay {
            if matches.isEmpty && isFiltering {
                SearchEmptyState(query: query.isEmpty ? selectedTag ?? "" : query)
            }
        }
        .searchable(text: $query, placement: .sidebar, prompt: "Find a note")
        .safeAreaInset(edge: .bottom) {
            HStack {
                Text(noteCount(matching: matches.count))
                    .font(.caption)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                Spacer()
                Menu {
                    Button("New Folder…", systemImage: "folder.badge.plus") { editFolder(nil) }
                    if !availableTags.isEmpty {
                        Picker("Filter by Tag", selection: $selectedTag) {
                            Text("All Tags").tag(nil as String?)
                            ForEach(availableTags, id: \.self) { tag in Text(tag).tag(Optional(tag)) }
                        }
                    }
                } label: {
                    Label("Organize Notes", systemImage: selectedTag == nil ? "folder" : "tag.fill")
                        .labelStyle(.iconOnly)
                        .foregroundStyle(SumlineAppearance.inkSecondary)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityIdentifier("organizeNotes")
                .accessibilityValue(selectedTag ?? "")
            }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(SumlineAppearance.sidebar)
                .overlay(alignment: .top) {
                    Rectangle().fill(SumlineAppearance.hairline).frame(height: 1)
                        .accessibilityHidden(true)
                }
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 248, max: 340)
        // Without `.contain` the identifier is copied onto the counter in the inset.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("notesSidebar")
        .alert(LocalizedStringKey(folderToRename == nil ? "New Folder" : "Rename Folder"), isPresented: $editingFolder) {
            TextField("Name", text: $folderName)
            Button("Save") { store.saveFolder(named: folderName, id: folderToRename?.id) }
                .disabled(!store.canNameFolder(folderName, excluding: folderToRename?.id))
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Remove Folder?", isPresented: Binding(
            get: { folderToRemove != nil },
            set: { if !$0 { folderToRemove = nil } }
        ), presenting: folderToRemove) { folder in
            Button("Remove Folder", role: .destructive) { store.removeFolder(folder.id) }
        } message: { folder in
            Text("Notes in “\(folder.name)” will move out of the folder.")
        }
        .onChange(of: availableTags) {
            if let selectedTag, !availableTags.contains(selectedTag) { self.selectedTag = nil }
        }
    }

    private func folderHeader(_ folder: NoteFolder) -> some View {
        Label(folder.name, systemImage: "folder")
            .accessibilityIdentifier("noteFolder")
            .contextMenu {
                Button("Rename…") { editFolder(folder) }
                Button("Remove Folder…", role: .destructive) { folderToRemove = folder }
            }
            .accessibilityAction(named: "Rename") { editFolder(folder) }
            .accessibilityAction(named: "Remove Folder") { folderToRemove = folder }
    }

    private func noteRows(_ notes: [Note], folders: [NoteFolder]) -> some View {
        ForEach(notes) { note in
            NoteCardView(note: note)
                .tag(note.id)
                .contextMenu {
                    pinAction(note)
                    Menu("Move to Folder") {
                        Button("No Folder") { store.moveNote(note.id, to: nil) }
                            .disabled(note.folderID == nil)
                        ForEach(folders) { folder in
                            Button(folder.name) { store.moveNote(note.id, to: folder.id) }
                                .disabled(note.folderID == folder.id)
                        }
                    }
                    .disabled(folders.isEmpty)
                    Button("Rename…", systemImage: "pencil") { onRename(note) }
                    Button("Duplicate", systemImage: "plus.square.on.square") { store.duplicate(note.id) }
                    Divider()
                    Button("Delete…", systemImage: "trash", role: .destructive) { onDelete(note) }
                }
                .accessibilityAction(named: Text(note.pinned ? "Unpin Note" : "Pin Note")) {
                    store.setPinned(!note.pinned, for: note.id)
                }
                .accessibilityActions {
                    if note.folderID != nil { Button("No Folder") { store.moveNote(note.id, to: nil) } }
                    ForEach(folders.filter { $0.id != note.folderID }) { folder in
                        Button("Move to “\(folder.name)”") { store.moveNote(note.id, to: folder.id) }
                    }
                }
                .accessibilityAction(named: "Rename") { onRename(note) }
                .accessibilityAction(named: "Duplicate") { store.duplicate(note.id) }
                .accessibilityAction(named: "Delete") { onDelete(note) }
        }
    }

    @ViewBuilder private func pinAction(_ note: Note) -> some View {
        if note.pinned {
            Button("Unpin Note", systemImage: "pin.slash") { store.setPinned(false, for: note.id) }
        } else {
            Button("Pin Note", systemImage: "pin") { store.setPinned(true, for: note.id) }
        }
    }

    private func editFolder(_ folder: NoteFolder?) {
        folderToRename = folder
        folderName = folder?.name ?? ""
        editingFolder = true
    }

    private var isFiltering: Bool { selectedTag != nil || !query.isEmpty }

    private var availableTags: [String] {
        var seen = Set<String>()
        return store.notes.flatMap(\.tags).filter { seen.insert($0.lowercased()).inserted }.sorted()
    }

    private func noteCount(matching count: Int) -> LocalizedStringKey {
        if isFiltering { return "\(count) of \(store.notes.count) notes" }
        return count == 1 ? "1 note" : "\(count) notes"
    }

    private var selection: Binding<UUID?> {
        Binding(get: { store.selectedID }, set: { id in
            if let note = store.notes.first(where: { $0.id == id }) { store.select(note) }
        })
    }

    private var filteredNotes: [Note] {
        let notes = selectedTag.map { tag in
            store.notes.filter { $0.tags.contains { $0.caseInsensitiveCompare(tag) == .orderedSame } }
        } ?? store.notes
        guard query.isEmpty == false else { return notes }
        if let comparison = NoteTotalQuery(query, rates: rates.current) {
            return notes.filter { comparison.matches(document: $0.text) }
        }
        return notes.filter { note in
            note.title.localizedCaseInsensitiveContains(query) ||
                note.text.localizedCaseInsensitiveContains(query) ||
                note.summary.localizedCaseInsensitiveContains(query) ||
                note.tags.contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }
}

/// The same empty search state in the notes sidebar and template gallery.
struct SearchEmptyState: View {
    let query: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(SumlineAppearance.emptySearchIconFont)
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .accessibilityHidden(true)
            Text("No Results for “\(query)”")
                .font(SumlineAppearance.emptySearchTitleFont)
                .foregroundStyle(SumlineAppearance.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Check the spelling or try a new search.")
                .font(SumlineAppearance.emptySearchDetailFont)
                .foregroundStyle(SumlineAppearance.inkSecondary)
        }
        .multilineTextAlignment(.center)
        .padding(12)
        .accessibilityElement(children: .contain)
    }
}
