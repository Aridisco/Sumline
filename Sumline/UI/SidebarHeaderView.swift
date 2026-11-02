import SwiftUI

struct SidebarHeaderView: View {
    let onNewNote: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Notes")
                    .font(.headline.weight(.semibold))
                Text("Your calculations")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("New Calculation", systemImage: "plus", action: onNewNote)
                .labelStyle(.iconOnly)
                .buttonStyle(WorkspaceToolbarButtonStyle())
                .accessibilityInputLabels(["New note", "Add calculation"])
        }
    }
}
