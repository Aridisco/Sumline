import SwiftUI

struct SidebarAppearanceEditor: View {
    let name: String
    let defaultSymbol: String
    let initial: SidebarItemAppearance?
    let onSave: (SidebarItemAppearance?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var appearance = SidebarItemAppearance()

    private let symbols: [(String, LocalizedStringKey)] = [
        ("folder", "Folder"), ("doc.text", "Document"), ("bookmark", "Bookmark"), ("star", "Star"),
        ("briefcase", "Briefcase"), ("house", "Home"), ("airplane", "Airplane"), ("cart", "Cart"),
        ("calendar", "Calendar"), ("chart.bar", "Chart"), ("creditcard", "Credit Card"), ("graduationcap", "Education")
    ]

    private let tints: [(String?, LocalizedStringKey)] = [
        (nil, "Default"), ("lime", "Lime"), ("teal", "Teal"), ("violet", "Violet"), ("amber", "Amber"), ("rose", "Rose")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Appearance").font(.headline).accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                Image(systemName: appearance.symbol ?? defaultSymbol)
                    .foregroundStyle(SumlineAppearance.sidebarItemTint(appearance.color))
                    .accessibilityHidden(true)
                Text(name).lineLimit(1)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))

            VStack(alignment: .leading, spacing: 6) {
                Text("Icon").font(.subheadline)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    symbolButton(nil, title: "Default")
                    ForEach(symbols, id: \.0) { symbol, title in
                        symbolButton(symbol, title: title)
                    }
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Color").font(.subheadline)
                HStack(spacing: 8) {
                    ForEach(tints, id: \.0) { tint, title in
                        Button {
                            appearance.color = tint
                        } label: {
                            Image(systemName: appearance.color == tint ? "checkmark.circle.fill" : "circle.fill")
                                .foregroundStyle(SumlineAppearance.sidebarItemTint(tint))
                                .frame(width: 32, height: 32)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(title)
                        .accessibilityLabel(Text(title))
                        .accessibilityAddTraits(appearance.color == tint ? .isSelected : [])
                    }
                }
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Save") {
                    onSave(appearance == SidebarItemAppearance() ? nil : appearance)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .foregroundStyle(SumlineAppearance.ink)
        .padding(20)
        .frame(width: 345)
        .background(SumlineAppearance.sidebar)
        .onAppear { appearance = initial ?? SidebarItemAppearance() }
    }

    private func symbolButton(_ symbol: String?, title: LocalizedStringKey) -> some View {
        Button {
            appearance.symbol = symbol
        } label: {
            Image(systemName: symbol ?? "arrow.counterclockwise")
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(appearance.symbol == symbol ? SumlineAppearance.selection.opacity(0.16) : .clear,
                            in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(appearance.symbol == symbol ? .isSelected : [])
    }
}
