import SwiftUI

struct SidebarSearchField: View {
    @Binding var query: String

    var body: some View {
        TextField("Find a note", text: $query)
            .textFieldStyle(.plain)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(.primary.opacity(0.06), in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(.primary.opacity(0.06))
            }
            .accessibilityLabel("Find a note")
    }
}
