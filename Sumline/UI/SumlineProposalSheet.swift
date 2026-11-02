import SwiftUI

struct SumlineProposalSheet: View {
    let title: String
    let proposal: SumlineProposal
    var confirmTitle = "Insert"
    let apply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.title2.weight(.semibold))
            Text(proposal.rationale).foregroundStyle(.secondary)
            Text(proposal.lines.joined(separator: "\n"))
                .font(.system(.body, design: .monospaced))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            Label("Review the text: Sumline computes the results after you insert it.", systemImage: "checkmark.shield")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack {
                Button("Cancel", role: .cancel) { dismiss() }
                Spacer()
                Button(confirmTitle, action: { apply(); dismiss() })
                    .keyboardShortcut(.defaultAction)
                    .disabled(proposal.lines.isEmpty)
            }
        }
        .padding(24)
        .frame(minWidth: 480)
    }
}
