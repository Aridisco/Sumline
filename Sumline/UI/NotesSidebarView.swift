import SwiftUI
import UniformTypeIdentifiers

/// Native selection and keyboard navigation come from `List(.sidebar)`; the ground is the flat Sumline surface, not glass.
struct NotesSidebarView: View {
    let store: NoteStore
    let onRename: (Note) -> Void
    let onDelete: (Note) -> Void
    @State private var query = ""
    @State private var selectedTag: String?
    @State private var folderToRename: UUID?
    @FocusState private var folderNameFocused: Bool
    @State private var folderToRemove: NoteFolder?
    @State private var collapsedFolders: Set<UUID> = []
    @State private var appearanceItem: AppearanceItem?
    @State private var folderName = ""
    @Environment(CurrencyRateStore.self) private var rates
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var folderAnimation: Animation? { reduceMotion ? nil : .smooth(duration: 0.22) }

    var body: some View {
        let matches = filteredNotes
        let folders = store.orderedFolders
        let folderIDs = Set(folders.map(\.id))
        let unpinned = matches.filter { !$0.pinned }
        let groups = Dictionary(grouping: unpinned, by: \.folderID)
        let pinned = matches.filter(\.pinned)
        List(selection: selection) {
            if !pinned.isEmpty {
                Section("Pinned") { noteRows(pinned, folders: folders) }
            }
            Section {
                noteRows(unpinned.filter { $0.folderID.map(folderIDs.contains) != true }, folders: folders)
            } header: {
                Text("Notes")
                    .accessibilityIdentifier("sidebarRootNotes")
                    .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
                    .onDrop(of: [.utf8PlainText], isTargeted: nil) { providers in
                        receiveDrop(providers) { item in
                            if let id = noteDrop(item) { moveNote(id, to: nil) }
                        }
                    }
            }
            ForEach(folders) { folder in
                let notes = groups[folder.id, default: []]
                if !notes.isEmpty || !isFiltering {
                    folderHeader(folder)
                    if !collapsedFolders.contains(folder.id) || isFiltering {
                        noteRows(notes, folders: folders, indent: 18)
                    }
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
                    Group {
                        Button("New Folder…", systemImage: "folder.badge.plus", action: createFolder)
                        if !availableTags.isEmpty {
                            Picker("Filter by Tag", selection: $selectedTag) {
                                Text("All Tags").tag(nil as String?)
                                ForEach(availableTags, id: \.self) { tag in Text(tag).tag(Optional(tag)) }
                            }
                        }
                    }
                    .labelStyle(.titleAndIcon)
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
        .sheet(item: $appearanceItem) { item in
            SidebarAppearanceEditor(name: item.name, defaultSymbol: item.defaultSymbol, initial: item.appearance) {
                store.setAppearance($0, for: item.id)
            }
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

    @ViewBuilder
    private func folderHeader(_ folder: NoteFolder) -> some View {
        let collapsed = collapsedFolders.contains(folder.id) && !isFiltering
        let icon = folder.appearance?.symbol ?? "folder"
        HStack(spacing: 7) {
            if folderToRename == folder.id {
                Image(systemName: icon)
                    .foregroundStyle(SumlineAppearance.sidebarItemTint(folder.appearance?.color))
                    .accessibilityHidden(true)
                TextField("Name", text: $folderName)
                    .textFieldStyle(.roundedBorder)
                    .focused($folderNameFocused)
                    .accessibilityIdentifier("folderName")
                    .task { folderNameFocused = true }
                    .onSubmit { finishFolderRename(folder.id) }
                    .onExitCommand { folderToRename = nil }
                    .onChange(of: folderNameFocused) {
                        if !folderNameFocused && folderToRename == folder.id {
                            store.saveFolder(named: folderName, id: folder.id)
                            folderToRename = nil
                        }
                    }
            } else {
                Button {
                    withAnimation(folderAnimation) {
                        if collapsedFolders.remove(folder.id) == nil { collapsedFolders.insert(folder.id) }
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "chevron.right")
                            .rotationEffect(.degrees(collapsed ? 0 : 90))
                            .frame(width: 11)
                            .accessibilityHidden(true)
                        Image(systemName: icon)
                            .foregroundStyle(SumlineAppearance.sidebarItemTint(folder.appearance?.color))
                            .accessibilityHidden(true)
                        Text(folder.name).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("noteFolder")
                .accessibilityValue(Text(collapsed ? "Collapsed" : "Expanded"))
                .onDrag { dragProvider("sumline-folder:" + folder.id.uuidString) }

            }
        }
        .foregroundStyle(SumlineAppearance.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onDrop(of: [.utf8PlainText], isTargeted: nil) { providers in
            receiveDrop(providers) { item in
                if let id = noteDrop(item) {
                    moveNote(id, to: folder.id)
                } else if !isFiltering, let id = itemID(item, prefix: "sumline-folder:") {
                    withAnimation(folderAnimation) { _ = store.reorderFolder(id, relativeTo: folder.id) }
                }
            }
        }
        .contextMenu {
            Group {
                Button("Rename…", systemImage: "pencil") { editFolder(folder) }
                Button("Edit Appearance…", systemImage: "paintpalette") { editAppearance(folder) }
                reorderActions(ids: store.orderedFolders.map(\.id), item: folder.id, reorder: store.reorderFolder)
                Button("Remove Folder…", systemImage: "trash", role: .destructive) { folderToRemove = folder }
            }
            .labelStyle(.titleAndIcon)
        }
        .accessibilityAction(named: "Rename") { editFolder(folder) }
        .accessibilityAction(named: "Edit Appearance") { editAppearance(folder) }
        .accessibilityAction(named: "Remove Folder") { folderToRemove = folder }
    }

    private func noteRows(_ notes: [Note], folders: [NoteFolder], indent: CGFloat = 0) -> some View {
        ForEach(notes) { note in
            NoteCardView(note: note)
                .padding(.leading, indent)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .tag(note.id)
                .onDrag { dragProvider("sumline-note:" + note.id.uuidString) }
                .onDrop(of: [.utf8PlainText], isTargeted: nil) { providers in
                    guard !isFiltering else { return false }
                    return receiveDrop(providers) { item in
                        if let id = noteDrop(item) {
                            withAnimation(folderAnimation) { _ = store.reorderNote(id, relativeTo: note.id) }
                        }
                    }
                }
                .contextMenu {
                    Group {
                        pinAction(note)
                        Menu("Move to Folder", systemImage: "folder") {
                            Button("No Folder", systemImage: "folder.badge.minus") { moveNote(note.id, to: nil) }
                                .disabled(note.folderID == nil)
                            ForEach(folders) { folder in
                                Button(folder.name, systemImage: folder.appearance?.symbol ?? "folder") { moveNote(note.id, to: folder.id) }
                                    .disabled(note.folderID == folder.id)
                            }
                        }
                        .disabled(folders.isEmpty)
                        reorderActions(ids: notes.map(\.id), item: note.id, reorder: store.reorderNote)
                        Button("Rename…", systemImage: "pencil") { onRename(note) }
                        Button("Edit Appearance…", systemImage: "paintpalette") { editAppearance(note) }
                        Button("Duplicate", systemImage: "plus.square.on.square") { store.duplicate(note.id) }
                        Divider()
                        Button("Delete…", systemImage: "trash", role: .destructive) { onDelete(note) }
                    }
                    .labelStyle(.titleAndIcon)
                }
                .accessibilityAction(named: Text(note.pinned ? "Unpin Note" : "Pin Note")) {
                    store.setPinned(!note.pinned, for: note.id)
                }
                .accessibilityActions {
                    if note.folderID != nil { Button("No Folder") { moveNote(note.id, to: nil) } }
                    ForEach(folders.filter { $0.id != note.folderID }) { folder in
                        Button("Move to “\(folder.name)”") { moveNote(note.id, to: folder.id) }
                    }
                }
                .accessibilityAction(named: "Rename") { onRename(note) }
                .accessibilityAction(named: "Edit Appearance") { editAppearance(note) }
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

    @ViewBuilder
    private func reorderActions(ids: [UUID], item: UUID, reorder: @escaping (UUID, UUID) -> Bool) -> some View {
        if !isFiltering, let index = ids.firstIndex(of: item) {
            Button("Move Up", systemImage: "arrow.up") { _ = reorder(item, ids[index - 1]) }
                .disabled(index == 0)
            Button("Move Down", systemImage: "arrow.down") { _ = reorder(item, ids[index + 1]) }
                .disabled(index + 1 == ids.count)
        }
    }

    private func createFolder() {
        var index = 1
        var name = String(localized: "New Folder")
        while !store.canNameFolder(name) {
            index += 1
            name = String(localized: "New Folder \(index)")
        }
        if let id = store.saveFolder(named: name) {
            query = ""
            selectedTag = nil
            folderName = name
            folderToRename = id
        }
    }

    private func editFolder(_ folder: NoteFolder) {
        folderName = folder.name
        folderToRename = folder.id
    }

    private func finishFolderRename(_ id: UUID) {
        if store.saveFolder(named: folderName, id: id) != nil { folderToRename = nil }
    }

    private func editAppearance(_ folder: NoteFolder) {
        appearanceItem = AppearanceItem(id: folder.id, name: folder.name, defaultSymbol: "folder", appearance: folder.appearance)
    }

    private func editAppearance(_ note: Note) {
        appearanceItem = AppearanceItem(id: note.id, name: note.title, defaultSymbol: "doc.text", appearance: note.appearance)
    }

    private func moveNote(_ id: UUID, to folderID: UUID?) {
        guard store.notes.contains(where: { $0.id == id }) else { return }
        withAnimation(folderAnimation) {
            store.moveNote(id, to: folderID)
            if let folderID { collapsedFolders.remove(folderID) }
        }
    }

    private func dragProvider(_ item: String) -> NSItemProvider {
        let provider = NSItemProvider()
        provider.registerDataRepresentation(for: .utf8PlainText, visibility: .ownProcess) { completion in
            completion(Data(item.utf8), nil)
            return nil
        }
        return provider
    }

    private func receiveDrop(_ providers: [NSItemProvider], apply: @escaping @MainActor (String) -> Void) -> Bool {
        guard providers.count == 1, let provider = providers.first else { return false }
        _ = provider.loadDataRepresentation(for: .utf8PlainText) { data, _ in
            guard let data, let item = String(data: data, encoding: .utf8) else { return }
            Task { @MainActor in apply(item) }
        }
        return true
    }

    private func itemID(_ item: String, prefix: String) -> UUID? {
        guard item.hasPrefix(prefix) else { return nil }
        return UUID(uuidString: String(item.dropFirst(prefix.count)))
    }

    private func noteDrop(_ item: String) -> UUID? {
        guard let id = itemID(item, prefix: "sumline-note:"),
              store.notes.contains(where: { $0.id == id }) else { return nil }
        return id
    }

    private struct AppearanceItem: Identifiable {
        let id: UUID
        let name: String
        let defaultSymbol: String
        let appearance: SidebarItemAppearance?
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
