import SwiftUI

struct SumlineReceiptSheet: View {
    let receipt: SumlineReceipt
    let apply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Extracted Receipt").font(.title2.weight(.semibold)).fontDesign(.serif)
            LabeledContent("Merchant", value: receipt.merchant)
            if receipt.currency.isEmpty == false { LabeledContent("Currency", value: receipt.currency) }
            if let subtotal = receipt.subtotal { LabeledContent("Subtotal", value: subtotal.formatted()) }
            if let tax = receipt.tax { LabeledContent("Tax", value: tax.formatted()) }
            if let total = receipt.total { LabeledContent("Total", value: total.formatted()) }
            if receipt.items.isEmpty == false {
                Divider()
                ForEach(Array(receipt.items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name)
                        HStack(spacing: 10) {
                            if let quantity = item.quantity { Text("Quantity: \(quantity.formatted())") }
                            if let unitPrice = item.unitPrice { Text("Price: \(unitPrice.formatted())") }
                            if let total = item.total { Text("Total: \(total.formatted())") }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
            }
            Text("Check the data before adding it: the note is not changed until you confirm.")
                .font(.footnote).foregroundStyle(.secondary)
            HStack { Button("Cancel", role: .cancel) { dismiss() }; Spacer(); Button("Add to Note") { apply(); dismiss() }.keyboardShortcut(.defaultAction) }
        }
        .padding(24).frame(minWidth: 420)
    }
}
