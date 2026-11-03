import SwiftUI

struct NotesSidebarView: View {
    let store: NoteStore
    let onToggleSidebar: () -> Void
    let onRename: (Note) -> Void
    let onDelete: (Note) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var query = ""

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
