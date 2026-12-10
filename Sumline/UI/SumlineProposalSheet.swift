import SwiftUI

/// R07 sheet style for an AI proposal (Suggested Fix, Suggestion, Scenario): nothing reaches the note until confirmed.
struct SumlineProposalSheet: View {
    let title: LocalizedStringResource
    let proposal: SumlineProposal
    var confirmTitle: LocalizedStringResource = "Insert"
    let apply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(SumlineAppearance.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(proposal.rationale)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            hairline
            VStack(alignment: .leading, spacing: 12) {
                if proposal.lines.isEmpty {
                    Text("Sumline couldn’t suggest any lines.")
                        .foregroundStyle(SumlineAppearance.inkSecondary)
                } else {
                    Text(proposal.lines.joined(separator: "\n"))
                        .font(Font(SumlineAppearance.editorFont(size: 14, weight: .regular) as CTFont))
                        .foregroundStyle(SumlineAppearance.ink)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
                        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).strokeBorder(SumlineAppearance.hairline))
                    Text("Sumline calculates the results after you confirm.")
                        .font(.footnote)
                        .foregroundStyle(SumlineAppearance.inkSecondary)
                }
            }
            .padding(24)
            hairline
            HStack(spacing: 10) {
                Spacer()
                Button { dismiss() } label: {
                    HStack(spacing: 8) { Text(proposal.lines.isEmpty ? "Close" : "Cancel"); KeyCap(key: "esc") }
                }
                .buttonStyle(SumlineSecondaryButtonStyle())
                // With nothing to confirm, Close is the only button, so Return closes too (Escape via onExitCommand).
                .keyboardShortcut(proposal.lines.isEmpty ? .defaultAction : .cancelAction)
                if proposal.lines.isEmpty == false {
                    Button { apply(); dismiss() } label: { HStack(spacing: 8) { Text(confirmTitle); KeyCap(key: "↩") } }
                        .buttonStyle(SumlinePrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(16)
        }
        .onExitCommand { dismiss() }
        .frame(width: 520)
        .background(SumlineAppearance.sidebar)
    }

    private var hairline: some View {
        Rectangle().fill(SumlineAppearance.hairline).frame(height: 1)
    }
}
