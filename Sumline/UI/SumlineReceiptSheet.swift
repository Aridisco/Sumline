import SwiftUI

/// R07 receipt style: the extracted receipt printed on light paper, reviewed before anything reaches the note.
struct SumlineReceiptSheet: View {
    let receipt: SumlineReceipt
    let apply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            paper
            HStack(spacing: 10) {
                Spacer()
                Button { dismiss() } label: { HStack(spacing: 8) { Text("Cancel"); KeyCap(key: "esc") } }
                    .buttonStyle(SumlineSecondaryButtonStyle())
                    .keyboardShortcut(.cancelAction)
                Button { apply(); dismiss() } label: { HStack(spacing: 8) { Text("Add to Note"); KeyCap(key: "↩") } }
                    .buttonStyle(SumlinePrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 440)
        .background(SumlineAppearance.sidebar)
    }

    private var paper: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 2) {
                Text(receipt.merchant).font(mono(15, .semibold)).multilineTextAlignment(.center)
                Text("Extracted Receipt").font(mono(12)).foregroundStyle(SumlineAppearance.inkSecondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if receipt.items.isEmpty == false {
                cut
                ForEach(Array(receipt.items.enumerated()), id: \.offset) { _, item in
                    row(Text(verbatim: itemLabel(item)), itemAmount(item))
                }
            }
            cut
            if let subtotal = receipt.subtotal { row(Text("Subtotal"), amount(subtotal)) }
            if let tax = receipt.tax { row(Text("Tax"), amount(tax)) }
            if let total = receipt.total { row(Text("Total"), amount(total), strong: true) }
            cut
            Text("Nothing is added to the note until you confirm.")
                .font(mono(11))
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(mono(13))
        .foregroundStyle(SumlineAppearance.ink)
        .padding(EdgeInsets(top: 20, leading: 20, bottom: 14, trailing: 20))
        .background(SumlineAppearance.paper, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small))
        // Keeps the paper visible where it matches the sheet ground (Increase Contrast, light).
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small).strokeBorder(SumlineAppearance.hairline))
        // Paper is always light, so it is drawn in the light roles.
        .environment(\.colorScheme, .light)
    }

    private func itemLabel(_ item: SumlineReceipt.Item) -> String {
        guard let quantity = item.quantity, quantity != 1 else { return item.name }
        return "\(quantity.formatted()) × \(item.name)"
    }

    /// The line total; without one, the unit price marked "@" so it is not read as the total
    /// (the note gets "quantity * unit price" and the engine does the multiplication).
    private func itemAmount(_ item: SumlineReceipt.Item) -> String {
        if let total = item.total { return amount(total) }
        guard let unitPrice = item.unitPrice else { return "—" }
        return item.quantity.map { $0 != 1 } == true ? "@ \(amount(unitPrice))" : amount(unitPrice)
    }

    /// Two decimals in the user's locale, with the currency code as extracted.
    private func amount(_ value: Double) -> String {
        let number = value.formatted(.number.precision(.fractionLength(2)))
        return receipt.currency.isEmpty ? number : "\(number) \(receipt.currency)"
    }

    private func row(_ label: Text, _ value: String, strong: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline) {
            label
            Spacer(minLength: 8)
            Text(verbatim: value).lineLimit(1).minimumScaleFactor(0.8)
        }
        .font(mono(strong ? 16 : 13, strong ? .semibold : .regular))
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var cut: some View {
        ReceiptCut()
            .stroke(SumlineAppearance.inkTertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .frame(height: 1)
            .padding(.vertical, 12)
            .accessibilityHidden(true)
    }

    private func mono(_ size: CGFloat, _ weight: SumlineAppearance.Weight = .regular) -> Font {
        Font(SumlineAppearance.editorFont(size: size, weight: weight) as CTFont)
    }
}
