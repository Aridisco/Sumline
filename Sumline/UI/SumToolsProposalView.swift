import SwiftUI

/// The inspector's column while a SumTools rewrite waits: what it changes, on a receipt, and the two ways out.
/// The counts and totals come from the engine (`SumToolsReview`), never from the model.
struct SumToolsProposalView: View {
    let review: SumToolsReview
    let linesHealed: Int
    let errorsLeft: Int
    let totalBefore: String?
    let totalAfter: String?

    var body: some View {
        ScrollView {
            receipt
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
        }
        .background(SumlineAppearance.sidebar)
        .accessibilityIdentifier("sumToolsProposal")
    }

    private var receipt: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 0) {
                Text("Proposal").font(mono(13, .semibold))
                Text("SumTools · not applied yet")
                    .font(mono(12))
                    .foregroundStyle(SumlineAppearance.inkSecondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            cut
            row("lines fixed", "\(review.fixed)")
            if review.added > 0 { row("lines added", "\(review.added)") }
            if review.removed > 0 { row("lines removed", "\(review.removed)") }
            row("lines healed", "\(linesHealed)")
            row("errors left", "\(errorsLeft)")
            cut
            row("total before", totalBefore ?? "—", strong: true)
            row("total after", totalAfter ?? "—", strong: true)
            cut
            Text("Checked by the engine. Nothing is written until you apply.")
                .font(mono(11))
                .lineSpacing(2)
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(mono(13))
        .lineSpacing(4)
        .foregroundStyle(SumlineAppearance.ink)
        .padding(EdgeInsets(top: 20, leading: 18, bottom: 14, trailing: 18))
        .background(SumlineAppearance.paper, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small))
        // Paper is always light, so it is drawn in the light roles.
        .environment(\.colorScheme, .light)
    }

    private func row(_ label: LocalizedStringKey, _ value: String, strong: Bool = false) -> some View {
        HStack {
            Text(label)
            Spacer(minLength: 8)
            Text(value).lineLimit(1).minimumScaleFactor(0.8).layoutPriority(1)
        }
        .font(mono(13, strong ? .semibold : .regular))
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


/// The small actions of a SumTools review: Keep / Drop beside a change, Discard / Apply all in the bar.
/// Filled is lime with graphite text (12:1); the other is a hairline outline on the sidebar ground.
struct SumToolsChipStyle: ButtonStyle {
    let filled: Bool
    var large = false
    /// A quiet lime wash with the variable ink, for an offer that sits in the text (the Fix chip, sheet S2 · A).
    var tinted = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: large ? 12.5 : 11, weight: filled ? .semibold : .regular))
            .foregroundStyle(filled ? Color(nsColor: SumlineAppearance.graphite)
                : tinted ? Color(nsColor: SumlineAppearance.syntaxColor(for: .variable)) : SumlineAppearance.ink)
            .padding(.leading, large ? 12 : 8)
            .padding(.trailing, large ? 10 : 8)
            .frame(height: large ? 28 : 22)
            .background(filled ? SumlineAppearance.mark : tinted ? SumlineAppearance.selection.opacity(0.14) : SumlineAppearance.sidebar,
                        in: RoundedRectangle(cornerRadius: large ? SumlineAppearance.Radius.medium : 6))
            .overlay(RoundedRectangle(cornerRadius: large ? SumlineAppearance.Radius.medium : 6)
                .strokeBorder(filled || tinted ? .clear : SumlineAppearance.hairline))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .contentShape(.rect(cornerRadius: SumlineAppearance.Radius.medium))
    }
}
