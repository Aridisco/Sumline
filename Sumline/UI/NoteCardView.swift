import SwiftUI

/// One row of the notes sidebar. Selection and its highlight come from the system list.
struct NoteCardView: View {
    let note: Note
    var pulse = 0
    var selected = false
    @Environment(CurrencyRateStore.self) private var rates
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue

    private var lineCountLabel: String {
        let count = note.text.split(whereSeparator: \.isNewline).filter { $0.trimmingCharacters(in: .whitespaces).isEmpty == false }.count
        return count == 1 ? String(localized: "1 line") : String(localized: "\(count) lines")
    }

    var body: some View {
        let total = NoteVariables.headline(of: CalculatorEngine(rates: rates.current).evaluate(document: note.text))?
            .formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    title
                    detail
                }
                .frame(minWidth: 105, alignment: .leading)
                Spacer(minLength: 4)
                totalLabel(total).fixedSize(horizontal: true, vertical: false)
            }
            VStack(alignment: .leading, spacing: 2) {
                title
                HStack(spacing: 6) {
                    detail
                    Spacer(minLength: 0)
                    totalLabel(total).layoutPriority(1)
                }
            }
        }
        .padding(.leading, note.pinned ? 8 : 0)
        .padding(.vertical, 5)
        .overlay(alignment: .leading) {
            if note.pinned {
                RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small)
                    .fill(SumlineAppearance.accent)
                    .frame(width: 3)
                    .padding(.vertical, 3)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(selected ? SumlineAppearance.rowSelectedInk : SumlineAppearance.ink)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel("\(note.title), modified \(note.modifiedAt.formatted(date: .abbreviated, time: .shortened)), \(lineCountLabel)\(total.map { ", total \($0)" } ?? "")")
    }

    private var title: some View {
        HStack(spacing: 6) {
            if note.appearance?.symbol != nil || note.appearance?.emoji != nil {
                SidebarItemIcon(appearance: note.appearance, defaultSymbol: "doc.text", pulse: pulse)
                    .accessibilityHidden(true)
            }
            Text(note.title)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(note.appearance?.symbol == nil && note.appearance?.emoji == nil && note.appearance?.color != nil
                                 ? SumlineAppearance.sidebarItemTint(note.appearance?.color) : selected ? SumlineAppearance.rowSelectedInk : SumlineAppearance.ink)
        }
        .help(note.title)
    }

    private var detail: some View {
        // Redraw every minute, or "now" would stay "now" until something else invalidates the row.
        TimelineView(.everyMinute) { _ in
            Text("\(note.modifiedAt, format: .relative(presentation: .named)) · \(lineCountLabel)")
                .font(.caption)
                .foregroundStyle(selected ? SumlineAppearance.rowSelectedInkSecondary : SumlineAppearance.inkSecondary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func totalLabel(_ total: String?) -> some View {
        if let total {
            Text(total)
                .font(Font(SumlineAppearance.editorFont(size: 13, weight: .semibold) as CTFont))
                .foregroundStyle(selected ? SumlineAppearance.rowSelectedTotal : SumlineAppearance.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .help(total)
        }
    }
}
