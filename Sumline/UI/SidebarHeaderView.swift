import SwiftUI

struct SidebarHeaderView: View {
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Notes")
                    .font(.title3.weight(.semibold))
                    .fontDesign(.serif)
                Text("Your calculations")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}
