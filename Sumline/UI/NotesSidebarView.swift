import SwiftUI

/// Native selection and keyboard navigation come from `List(.sidebar)`; the ground is the flat Sumline surface, not glass.
struct NotesSidebarView: View {
    let store: NoteStore
    let onRename: (Note) -> Void
    let onDelete: (Note) -> Void
    @State private var query = ""
    @Environment(CurrencyRateStore.self) private var rates

    var body: some View {
        let matches = filteredNotes
        List(selection: selection) {
            Section("Notes") {
                ForEach(matches) { note in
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
            if matches.isEmpty && query.isEmpty == false {
                SearchEmptyState(query: query)
            }
        }
        .searchable(text: $query, placement: .sidebar, prompt: "Find a note")
        .safeAreaInset(edge: .bottom) {
            Text(noteCount(matching: matches.count))
                .font(.caption)
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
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
    }

    private func noteCount(matching count: Int) -> LocalizedStringKey {
        if !query.isEmpty { return "\(count) of \(store.notes.count) notes" }
        return count == 1 ? "1 note" : "\(count) notes"
    }

    private var selection: Binding<UUID?> {
        Binding(get: { store.selectedID }, set: { id in
            if let note = store.notes.first(where: { $0.id == id }) { store.select(note) }
        })
    }

    private var filteredNotes: [Note] {
        guard query.isEmpty == false else { return store.notes }
        if let comparison = NoteTotalQuery(query, rates: rates.current) {
            return store.notes.filter { comparison.matches(document: $0.text) }
        }
        return store.notes.filter { note in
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
