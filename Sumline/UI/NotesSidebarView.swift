import SwiftUI

/// Native selection and keyboard navigation come from `List(.sidebar)`; the ground is the flat Sumline surface, not glass.
struct NotesSidebarView: View {
    let store: NoteStore
    let onRename: (Note) -> Void
    let onDelete: (Note) -> Void
    @State private var query = ""

    var body: some View {
        List(selection: selection) {
            Section("Notes") {
                ForEach(filteredNotes) { note in
                    NoteCardView(note: note)
                        .tag(note.id)
                        .contextMenu {
                            Button("Rename…", systemImage: "pencil") { onRename(note) }
                            Button("Duplicate", systemImage: "plus.square.on.square") { store.duplicate(note.id) }
                            Divider()
                            Button("Delete…", systemImage: "trash", role: .destructive) { onDelete(note) }
                        }
                        .accessibilityAction(named: "Rename") { onRename(note) }
                        .accessibilityAction(named: "Duplicate") { store.duplicate(note.id) }
                        .accessibilityAction(named: "Delete") { onDelete(note) }
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(SumlineAppearance.sidebar)
        .overlay {
            if filteredNotes.isEmpty && query.isEmpty == false {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, placement: .sidebar, prompt: "Find a note")
        .safeAreaInset(edge: .bottom) {
            Text(store.notes.count == 1 ? String(localized: "1 note") : String(localized: "\(store.notes.count) notes"))
                .font(.caption)
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
        .navigationSplitViewColumnWidth(min: 220, ideal: 248, max: 340)
        // Without `.contain` the identifier is copied onto the counter in the inset.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("notesSidebar")
    }

    private var selection: Binding<UUID?> {
        Binding(get: { store.selectedID }, set: { id in
            if let note = store.notes.first(where: { $0.id == id }) { store.select(note) }
        })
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
