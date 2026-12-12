import SwiftUI

/// A sidebar of our own rows instead of `List(.sidebar)`: the table behind a `List` tracks the mouse for selection
/// and fights any drag we start on a row. Here the rows, the drag and the drop line are ours, as in a layers panel.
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
    @State private var rowFrames: [String: CGRect] = [:]
    @State private var drag: DragState?
    @State private var plan: DropPlan?
    @State private var hoveredRow: String?
    @State private var folderPulse: [UUID: Int] = [:]
    @State private var settledNote: UUID?
    @State private var notePulse: [UUID: Int] = [:]
    @GestureState private var isDragging = false
    @Environment(CurrencyRateStore.self) private var rates
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let space = "sidebarContent"
    private var folderAnimation: Animation? { reduceMotion ? nil : .smooth(duration: 0.22) }

    private enum Row: Identifiable {
        case header(String, root: Bool)
        case folder(NoteFolder)
        case note(Note, indent: CGFloat)

        var id: String {
            switch self {
            case .header(let title, _): "header-\(title)"
            case .folder(let folder): "folder-\(folder.id)"
            case .note(let note, _): "note-\(note.id)"
            }
        }
    }

    private enum DragItem: Equatable {
        case note(UUID)
        case folder(UUID)
    }

    private struct DragState {
        let item: DragItem
        let rowID: String
        let rows: [Row]
        var location: CGPoint
    }

    /// Where the dragged item would land if released now.
    private enum DropPlan: Equatable {
        case intoFolder(UUID)
        case intoRoot
        case beside(rowID: String, target: UUID, after: Bool)
    }

    var body: some View {
        let matches = filteredNotes
        let rows = makeRows(matches)
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(rows) { row in rowView(row, folders: store.orderedFolders) }
            }
            .animation(folderAnimation, value: rows.map(\.id))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Notes")
            .coordinateSpace(name: Self.space)
            .overlay(alignment: .topLeading) { dragGhost }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .scrollContentBackground(.hidden)
        .background(SumlineAppearance.sidebar)
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { moveSelection(by: -1, in: rows) }
        .onKeyPress(.downArrow) { moveSelection(by: 1, in: rows) }
        .overlay {
            if matches.isEmpty && isFiltering {
                SearchEmptyState(query: query.isEmpty ? selectedTag ?? "" : query)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            SidebarSearchField(text: $query)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
        }
        .safeAreaInset(edge: .bottom) {
            HStack {
                Text(noteCount(matching: matches.count))
                    .font(.caption)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                Spacer()
                if !availableTags.isEmpty {
                    Menu {
                        Picker("Filter by Tag", selection: $selectedTag) {
                            Text("All Tags").tag(nil as String?)
                            ForEach(availableTags, id: \.self) { tag in Text(tag).tag(Optional(tag)) }
                        }
                    } label: {
                        Label("Filter by Tag", systemImage: selectedTag == nil ? "tag" : "tag.fill")
                            .labelStyle(.iconOnly)
                            .foregroundStyle(SumlineAppearance.inkSecondary)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .accessibilityIdentifier("organizeNotes")
                    .accessibilityValue(selectedTag ?? "")
                }
                Button(action: createFolder) {
                    Image(systemName: "folder.badge.plus")
                        .symbolEffect(.bounce, options: .nonRepeating, value: reduceMotion ? 0 : store.folders.count)
                        .foregroundStyle(SumlineAppearance.inkSecondary)
                }
                .buttonStyle(.plain)
                .help("New Folder")
                .accessibilityLabel("New Folder")
                .accessibilityIdentifier("newFolder")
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
        // Resting on a closed folder opens it, so a note can be placed among its contents.
        .task(id: plan) {
            guard case .intoFolder(let id) = plan, collapsedFolders.contains(id) else { return }
            try? await Task.sleep(for: .milliseconds(700))
            if !Task.isCancelled, plan == .intoFolder(id) { withAnimation(folderAnimation) { _ = collapsedFolders.remove(id) } }
        }
        .onChange(of: store.notes.map(\.id)) { old, new in
            if let added = Set(new).subtracting(old).first, Set(new).count == new.count, new.count == old.count + 1 { celebrate(note: added, folder: nil) }
        }
        .onChange(of: store.folders.map(\.id)) { old, new in
            if let added = Set(new).subtracting(old).first, new.count == old.count + 1 { celebrate(note: added, folder: nil) }
        }
        .onChange(of: isDragging) {
            if !isDragging { drag = nil; plan = nil }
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

    private func makeRows(_ matches: [Note]) -> [Row] {
        let folders = store.orderedFolders
        let folderIDs = Set(folders.map(\.id))
        let unpinned = matches.filter { !$0.pinned }
        let groups = Dictionary(grouping: unpinned, by: \.folderID)
        let pinned = matches.filter(\.pinned)
        var rows: [Row] = []
        if !pinned.isEmpty {
            rows.append(.header("Pinned", root: false))
            rows += pinned.map { .note($0, indent: 0) }
        }
        rows.append(.header("Notes", root: true))
        rows += unpinned.filter { $0.folderID.map(folderIDs.contains) != true }.map { .note($0, indent: 0) }
        for folder in folders {
            let notes = groups[folder.id, default: []]
            guard !notes.isEmpty || !isFiltering else { continue }
            rows.append(.folder(folder))
            if !collapsedFolders.contains(folder.id) || isFiltering {
                rows += notes.map { .note($0, indent: 18) }
            }
        }
        return rows
    }

    // MARK: Rows

    @ViewBuilder
    private func rowView(_ row: Row, folders: [NoteFolder]) -> some View {
        Group {
            switch row {
            case .header(let title, let root):
                Text(LocalizedStringKey(title))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .accessibilityIdentifier(root ? "sidebarRootNotes" : "sidebarPinned")
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                    .padding(.horizontal, 8)
                    .background(dropHighlight(plan == .intoRoot && root))
            case .folder(let folder):
                folderRow(folder)
                    .background(dropHighlight(plan == .intoFolder(folder.id)))
            case .note(let note, let indent):
                noteRow(note, indent: indent, folders: folders)
            }
        }
        .opacity(drag?.rowID == row.id ? 0.35 : 1)
        .transition(reduceMotion ? .identity : .opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
        .overlay(alignment: lineAlignment(for: row.id)) { dropLine(for: row) }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { rowFrames[row.id] = $0 }
    }

    private func noteRow(_ note: Note, indent: CGFloat, folders: [NoteFolder]) -> some View {
        let selected = store.selectedID == note.id
        let rowID = Row.note(note, indent: indent).id
        return NoteCardView(note: note, pulse: notePulse[note.id, default: 0], selected: selected)
            .padding(.leading, indent)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(rowBackground(selected: selected, hovered: hoveredRow == rowID))
            .background(settleHighlight(settledNote == note.id))
            .contentShape(Rectangle())
            .onHover { hoveredRow = $0 ? rowID : (hoveredRow == rowID ? nil : hoveredRow) }
            .onTapGesture { store.select(note) }
            .gesture(dragGesture(.note(note.id), rowID: rowID), isEnabled: !isFiltering)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .popover(isPresented: appearancePopover(for: note.id), arrowEdge: .trailing) { appearanceContent(note.id) }
            .sumlineContextMenu {
                [
                    note.pinned
                        ? .button("Unpin Note", icon: "MenuUnpin") { store.setPinned(false, for: note.id) }
                        : .button("Pin Note", icon: "MenuPin") { store.setPinned(true, for: note.id) },
                    .submenu("Move to Folder", icon: "MenuMoveToFolder", disabled: folders.isEmpty,
                             [.button("No Folder", icon: "MenuNoFolder", disabled: note.folderID == nil) { moveNote(note.id, to: nil) }, .separator]
                             + folders.map { folder in
                                 .button(folder.name, checked: note.folderID == folder.id,
                                         tint: SumlineAppearance.sidebarItemTint(folder.appearance?.color)) { moveNote(note.id, to: folder.id) }
                             }),
                    .separator,
                    .button("Rename…", icon: "MenuRename") { onRename(note) },
                    .button("Edit Appearance…", icon: "MenuAppearance") { editAppearance(note) },
                    .button("Duplicate", icon: "MenuDuplicate") { store.duplicate(note.id) },
                    .separator,
                    .button("Delete…", icon: "MenuDelete", destructive: true) { onDelete(note) },
                ]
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

    @ViewBuilder
    private func folderRow(_ folder: NoteFolder) -> some View {
        let collapsed = collapsedFolders.contains(folder.id) && !isFiltering
        let rowID = Row.folder(folder).id
        HStack(spacing: 7) {
            if folderToRename == folder.id {
                SidebarItemIcon(appearance: folder.appearance, defaultSymbol: "folder")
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
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(collapsed ? 0 : 90))
                    .frame(width: 11)
                    .accessibilityHidden(true)
                SidebarItemIcon(appearance: folder.appearance, defaultSymbol: "folder", pulse: folderPulse[folder.id, default: 0])
                    .accessibilityHidden(true)
                Text(folder.name).lineLimit(1)
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(SumlineAppearance.ink)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
        .background(rowBackground(selected: false, hovered: hoveredRow == rowID && folderToRename != folder.id))
        .background(settleHighlight(settledNote == folder.id))
        .contentShape(Rectangle())
        .onHover { hoveredRow = $0 ? rowID : (hoveredRow == rowID ? nil : hoveredRow) }
        .modifier(FolderInteraction(
            isEditing: folderToRename == folder.id,
            toggle: { withAnimation(folderAnimation) { toggle(folder.id) } },
            gesture: dragGesture(.folder(folder.id), rowID: rowID),
            dragEnabled: !isFiltering
        ))
        // While the name is being edited, the row must not hide the field's own identifier.
        .accessibilityIdentifier(folderToRename == folder.id ? "folderName" : "noteFolder")
        .accessibilityValue(Text(collapsed ? "Collapsed" : "Expanded"))
        .popover(isPresented: appearancePopover(for: folder.id), arrowEdge: .trailing) { appearanceContent(folder.id) }
        .sumlineContextMenu {
            [
                .button("Rename…", icon: "MenuRename") { editFolder(folder) },
                .button("Edit Appearance…", icon: "MenuAppearance") { editAppearance(folder) },
                .separator,
                .button("Remove Folder…", icon: "MenuDelete", destructive: true) { folderToRemove = folder },
            ]
        }
        .accessibilityAction(named: "Rename") { editFolder(folder) }
        .accessibilityAction(named: "Edit Appearance") { editAppearance(folder) }
        .accessibilityAction(named: "Remove Folder") { folderToRemove = folder }
    }

    private struct FolderInteraction<G: Gesture>: ViewModifier {
        let isEditing: Bool
        let toggle: () -> Void
        let gesture: G
        let dragEnabled: Bool

        func body(content: Content) -> some View {
            if isEditing {
                content
            } else {
                content
                    .onTapGesture(perform: toggle)
                    .gesture(gesture, isEnabled: dragEnabled)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction(.default, toggle)
            }
        }
    }

    private func appearancePopover(for id: UUID) -> Binding<Bool> {
        Binding(get: { appearanceItem?.id == id }, set: { if !$0 { appearanceItem = nil } })
    }

    @ViewBuilder
    private func appearanceContent(_ id: UUID) -> some View {
        if let item = appearanceItem, item.id == id {
            SidebarAppearancePopover(initial: item.appearance) { new in
                store.setAppearance(new, for: id)
                if reduceMotion { return }
                if store.folders.contains(where: { $0.id == id }) { folderPulse[id, default: 0] += 1 } else { notePulse[id, default: 0] += 1 }
            }
        }
    }

    private func settleHighlight(_ on: Bool) -> some View {
        RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
            .fill(SumlineAppearance.accent.opacity(on ? 0.22 : 0))
            .allowsHitTesting(false)
    }

    /// A folder that just received a note bounces its symbol, and the note flashes once where it landed.
    private func celebrate(note id: UUID, folder: UUID?) {
        guard !reduceMotion else { return }
        if let folder { folderPulse[folder, default: 0] += 1 }
        withAnimation(.easeOut(duration: 0.15)) { settledNote = id }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            withAnimation(.easeOut(duration: 0.6)) { if settledNote == id { settledNote = nil } }
        }
    }

    private func rowBackground(selected: Bool, hovered: Bool) -> some View {
        RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
            .fill(selected ? SumlineAppearance.rowSelectedFill : hovered && drag == nil ? SumlineAppearance.rowHover : .clear)
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
                        .strokeBorder(SumlineAppearance.rowSelectedOutline, lineWidth: 1)
                }
            }
    }

    private func toggle(_ id: UUID) {
        if collapsedFolders.remove(id) == nil { collapsedFolders.insert(id) }
    }

    private func moveSelection(by step: Int, in rows: [Row]) -> KeyPress.Result {
        let ids = rows.compactMap { row -> UUID? in if case .note(let note, _) = row { note.id } else { nil } }
        guard !ids.isEmpty else { return .ignored }
        let current = store.selectedID.flatMap(ids.firstIndex(of:))
        let next = min(max((current ?? (step > 0 ? -1 : ids.count)) + step, 0), ids.count - 1)
        if let note = store.notes.first(where: { $0.id == ids[next] }) { store.select(note) }
        return .handled
    }

    // MARK: Drag

    private func dragGesture(_ item: DragItem, rowID: String) -> some Gesture {
        DragGesture(minimumDistance: 5, coordinateSpace: .named(Self.space))
            .updating($isDragging) { _, state, _ in state = true }
            .onChanged { value in
                if drag == nil { drag = DragState(item: item, rowID: rowID, rows: makeRows(filteredNotes), location: value.location) }
                drag?.location = value.location
                let next = dropPlan(for: item, at: value.location)
                if next != plan { plan = next }
            }
            .onEnded { value in
                let final = dropPlan(for: item, at: value.location)
                drag = nil
                plan = nil
                if let final { commit(item, final) }
            }
    }

    private func dropPlan(for item: DragItem, at point: CGPoint) -> DropPlan? {
        guard let rows = drag?.rows,
              let row = rows.first(where: { rowFrames[$0.id].map { $0.minY <= point.y && point.y < $0.maxY } == true }),
              let frame = rowFrames[row.id] else { return nil }
        let after = point.y > frame.midY
        switch (item, row) {
        case (.note, .folder(let folder)):
            return .intoFolder(folder.id)
        case (.note, .header(_, let root)):
            return root ? .intoRoot : nil
        case (.note(let id), .note(let target, _)):
            guard id != target.id, let moved = store.notes.first(where: { $0.id == id }), moved.pinned == target.pinned else { return nil }
            return .beside(rowID: row.id, target: target.id, after: after)
        case (.folder(let id), .folder(let target)):
            return id == target.id ? nil : .beside(rowID: row.id, target: target.id, after: after)
        default:
            return nil
        }
    }

    private func commit(_ item: DragItem, _ plan: DropPlan) {
        withAnimation(folderAnimation) {
            switch (item, plan) {
            case (.note(let id), .intoFolder(let folder)):
                store.appendNote(id, to: folder)
                collapsedFolders.remove(folder)
                celebrate(note: id, folder: folder)
            case (.note(let id), .intoRoot):
                store.appendNote(id, to: nil)
                celebrate(note: id, folder: nil)
            case (.note(let id), .beside(_, let target, let after)):
                if store.placeNote(id, relativeTo: target, after: after) {
                    celebrate(note: id, folder: store.notes.first { $0.id == id }?.folderID)
                }
            case (.folder(let id), .beside(_, let target, let after)):
                store.placeFolder(id, relativeTo: target, after: after)
            default:
                break
            }
        }
    }

    private func ghostContent(_ row: Row) -> (String, String) {
        switch row {
        case .note(let note, _): (note.title, note.appearance?.symbol ?? "doc.text")
        case .folder(let folder): (folder.name, folder.appearance?.symbol ?? "folder")
        case .header(let title, _): (title, "")
        }
    }

    /// A small label that trails the pointer to its lower right, so the row under the pointer stays visible.
    @ViewBuilder
    private var dragGhost: some View {
        if let drag, let row = drag.rows.first(where: { $0.id == drag.rowID }) {
            let (title, symbol) = ghostContent(row)
            Label(title, systemImage: symbol)
                .lineLimit(1)
                .font(.callout)
                .foregroundStyle(SumlineAppearance.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .frame(maxWidth: 180)
                .fixedSize()
                .background(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).fill(SumlineAppearance.sidebar.opacity(0.92)))
                .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.hairline))
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .offset(x: drag.location.x + 14, y: drag.location.y + 16)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func dropHighlight(_ on: Bool) -> some View {
        RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
            .fill(SumlineAppearance.accent.opacity(on ? 0.14 : 0))
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.accent, lineWidth: on ? 1.5 : 0))
            .allowsHitTesting(false)
    }

    private func lineAlignment(for rowID: String) -> Alignment {
        if case .beside(rowID, _, let after) = plan, after { return .bottom }
        return .top
    }

    @ViewBuilder
    private func dropLine(for row: Row) -> some View {
        if case .beside(row.id, _, _) = plan {
            // Nested notes get a line that starts at their own indent.
            let indent: CGFloat = if case .note(_, let indent) = row { indent } else { 0 }
            Capsule().fill(SumlineAppearance.accent).frame(height: 2)
                .padding(.leading, 6 + indent)
                .padding(.trailing, 6)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder private func pinAction(_ note: Note) -> some View {
        if note.pinned {
            Button("Unpin Note", systemImage: "pin.slash") { store.setPinned(false, for: note.id) }
        } else {
            Button("Pin Note", systemImage: "pin") { store.setPinned(true, for: note.id) }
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
            celebrate(note: id, folder: folderID)
        }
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


/// The search field of sheet R12: 30 pt tall, 8 pt corners, a hairline that turns lime with a soft halo when focused.
private struct SidebarSearchField: View {
    @Binding var text: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .accessibilityHidden(true)
            TextField("Find a note", text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(SumlineAppearance.ink)
                .focused($focused)
                .onExitCommand { text = ""; focused = false }
                .accessibilityIdentifier("notesSearch")
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(SumlineAppearance.inkSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 9)
        .padding(.trailing, 6)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).fill(SumlineAppearance.canvas))
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
            .strokeBorder(focused ? SumlineAppearance.accent : SumlineAppearance.hairline, lineWidth: 1))
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium + 1.5)
            .stroke(SumlineAppearance.accent.opacity(focused ? 0.25 : 0), lineWidth: 3)
            .padding(-1.5)
            .allowsHitTesting(false))
        .animation(.easeOut(duration: 0.15), value: focused)
        // ⌘F, as the system search field offered.
        .background { Button("") { focused = true }.keyboardShortcut("f").opacity(0).accessibilityHidden(true) }
    }
}
