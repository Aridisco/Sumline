import SwiftUI

struct NotesSidebarView: View {
    let store: NoteStore
    let onToggleSidebar: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.undoManager) private var undoManager
    @State private var query = ""
    @State private var renaming: Note?
    @State private var renameText = ""
    @State private var deleting: Note?

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Color.clear
                    .frame(width: 66, height: 1)
                Button("Hide notes", systemImage: "sidebar.left", action: onToggleSidebar)
                    .labelStyle(.iconOnly)
                    .buttonStyle(WorkspaceToolbarButtonStyle())
                    .accessibilityLabel("Hide notes")
                    .help("Hide notes")
                Spacer(minLength: 0)
            }
            .frame(height: 44)
            .padding(.horizontal, 14)

            VStack(alignment: .leading, spacing: 16) {
                SidebarHeaderView()
                SidebarSearchField(query: $query)
                if filteredNotes.isEmpty && query.isEmpty == false {
                    ContentUnavailableView.search(text: query)
                }
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredNotes) { note in
                            NoteCardView(
                                note: note,
                                isSelected: note.id == store.selectedID,
                                action: { store.select(note) }
                            )
                            .contextMenu {
                                Button("Rename…", systemImage: "pencil") {
                                    renameText = note.title
                                    renaming = note
                                }
                                Button("Duplicate", systemImage: "plus.square.on.square") { store.duplicate(note.id) }
                                Divider()
                                Button("Delete…", systemImage: "trash", role: .destructive) { deleting = note }
                            }
                            .confirmationDialog(
                                "Delete “\(note.title)”?",
                                isPresented: Binding(get: { deleting?.id == note.id }, set: { if $0 == false { deleting = nil } })
                            ) {
                                Button("Delete", role: .destructive) { delete(note) }
                            } message: {
                                Text("You can undo this with ⌘Z.")
                            }
                        }
                    }
                }
                SidebarFooterView(count: store.notes.count)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 14)
            .padding(.top, 10)
        }
        .frame(width: 248)
        .background(SumlineAppearance.sidebar)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(SumlineAppearance.hairline)
                .frame(width: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Calculation notes")
        .accessibilityIdentifier("notesSidebar")
        .animation(reduceMotion ? .easeOut(duration: 0.14) : .smooth(duration: 0.26), value: store.selectedID)
        .alert("Rename Note", isPresented: Binding(get: { renaming != nil }, set: { if $0 == false { renaming = nil } })) {
            TextField("Title", text: $renameText)
            Button("Rename") {
                if let renaming { store.rename(renaming.id, to: renameText) }
            }
            .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Leave empty to use the note’s first line.")
        }
    }

    private func delete(_ note: Note) {
        guard let removed = store.delete(note.id) else { return }
        undoManager?.registerUndo(withTarget: store) { store in
            store.restore(removed.note, at: removed.index)
        }
        undoManager?.setActionName("Delete Note")
    }

    private var filteredNotes: [Note] {
        guard query.isEmpty == false else { return store.notes }
        return store.notes.filter { note in
            note.title.localizedCaseInsensitiveContains(query) ||
                note.text.localizedCaseInsensitiveContains(query) ||
                note.summary.localizedCaseInsensitiveContains(query) ||
                note.tags.contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }
}
