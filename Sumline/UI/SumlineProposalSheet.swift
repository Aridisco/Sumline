import SwiftUI

struct SumlineProposalSheet: View {
    let title: String
    let proposal: SumlineProposal
    var confirmTitle = "Insert"
    let apply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.title2.weight(.semibold)).fontDesign(.serif)
            Text(proposal.rationale).foregroundStyle(.secondary)
            if proposal.lines.isEmpty {
                Text("Sumline couldn’t suggest a replacement for this line.")
                    .foregroundStyle(.secondary)
            } else {
                Text(proposal.lines.joined(separator: "\n"))
                    .font(.body.monospacedDigit())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
                    .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).strokeBorder(SumlineAppearance.hairline))
                Text("Sumline calculates the results after you insert these lines.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            HStack {
                Button(proposal.lines.isEmpty ? "Close" : "Cancel", role: .cancel) { dismiss() }
                Spacer()
                if proposal.lines.isEmpty == false {
                    Button(confirmTitle, action: { apply(); dismiss() })
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(24)
        .frame(minWidth: 480)
    }
}
