import SwiftUI

/// The inspector's column while a SumTools rewrite waits: what it changes, on a receipt, and the two ways out.
/// The counts and totals come from the engine (`SumToolsReview`), never from the model.
struct SumToolsProposalView: View {
    let review: SumToolsReview
    let errorsSolved: Int
    let totalBefore: String?
    let totalAfter: String?
    let onApply: () -> Void
    let onDiscard: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    Circle().fill(SumlineAppearance.mark).frame(width: 6, height: 6)
                    Text(review.changes == 1 ? String(localized: "1 proposed change") : String(localized: "\(review.changes) proposed changes"))
                        .font(.caption)
                        .foregroundStyle(SumlineAppearance.inkSecondary)
                }
                .frame(height: 20)
                .padding(.top, 16)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                receipt

                VStack(spacing: 10) {
                    Button(action: onApply) {
                        HStack(spacing: 8) { Text("Apply"); KeyCap(key: "Tab") }.frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SumlinePrimaryButtonStyle())
                    .accessibilityHint("Or press Tab in the note")
                    .accessibilityIdentifier("applyProposal")
                    Button(action: onDiscard) {
                        HStack(spacing: 8) { Text("Discard"); KeyCap(key: "Esc") }.frame(maxWidth: .infinity)
                    }
                    .buttonStyle(SumlineSecondaryButtonStyle())
                    .accessibilityHint("Or press Escape in the note")
                    .accessibilityIdentifier("discardProposal")
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .ignoresSafeArea(.container, edges: .top)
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
            row("lines added", "\(review.added)")
            if review.removed > 0 { row("lines removed", "\(review.removed)") }
            row("errors solved", "\(errorsSolved)")
            cut
            row("total before", totalBefore ?? "—", strong: true)
            row("total after", totalAfter ?? "—", strong: true)
            cut
            Text("Proposal checked by the engine. Review it before applying.")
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
