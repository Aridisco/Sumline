import SwiftUI

struct SidebarFooterView: View {
    let count: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.caption)
                .accessibilityHidden(true)
            Text("\(count) saved")
                .font(.caption)
            Spacer()
            Text("⌘N")
                .font(.caption2.monospaced())
                .foregroundStyle(.tertiary)
        }
        .foregroundStyle(.secondary)
        .padding(.top, 2)
    }
}
