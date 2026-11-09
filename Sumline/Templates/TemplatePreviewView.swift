import SwiftUI

/// A template drawn the way the note will look: editor token colors, serif headings, results in their own column.
struct TemplatePreviewView: View {
    let title: String
    let summary: String
    /// nil for Blank.
    let category: SumlineTemplate.Category?
    /// The `{{fields}}` the user will be asked for, in order.
    let fields: [String]
    /// Fields that already have a typed value (only while filling).
    let filled: Set<String>
    /// The text to evaluate; nil draws an empty note.
    let text: String?
    @Environment(CurrencyRateStore.self) private var rates

    /// Wide enough for `2,147.2 EUR` at body size; longer results shrink rather than wrap.
    private static let resultWidth: CGFloat = 132

    private struct Row: Identifiable {
        let id: Int
        let source: AttributedString
        let result: String?
        let isHeading: Bool
        let isBlank: Bool
    }

    private var rows: [Row] {
        guard let text else { return [] }
        var scope = SyntaxScope()
        return CalculatorEngine(rates: rates.current).evaluate(document: text).map { line in
            let trimmed = line.source.trimmingCharacters(in: .whitespaces)
            var styled = AttributedString(line.source)
            for span in SyntaxHighlighter.spans(in: line.source, scope: &scope) {
                if let range = Range(span.range, in: styled) {
                    styled[range].foregroundColor = Color(nsColor: SumlineAppearance.syntaxColor(for: span.role))
                }
            }
            return Row(id: line.id, source: styled, result: line.displayResult, isHeading: trimmed.hasPrefix("#"), isBlank: trimmed.isEmpty)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if category != nil { fieldList }
                note
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(SumlineAppearance.canvas)
        .foregroundStyle(SumlineAppearance.ink)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Preview")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let category {
                Label(category.title, systemImage: category.symbol)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(SumlineAppearance.accent)
            }
            Text(title)
                .font(.system(.title, design: .serif).weight(.semibold))
            if summary.isEmpty == false {
                Text(summary)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// What the next step asks for; a check (not only color) marks the fields already typed.
    private var fieldList: some View {
        FlowLayout(spacing: 6) {
            if fields.isEmpty {
                chip(String(localized: "Ready to use"), symbol: "checkmark.circle", done: true)
            } else {
                Text("You’ll fill in")
                    .font(.subheadline)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .padding(.trailing, 2)
                ForEach(fields, id: \.self) { field in
                    let done = filled.contains(field)
                    chip(field, symbol: done ? "checkmark.circle.fill" : nil, done: done)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func chip(_ text: String, symbol: String?, done: Bool) -> some View {
        HStack(spacing: 4) {
            if let symbol { Image(systemName: symbol).foregroundStyle(SumlineAppearance.accent) }
            Text(text).lineLimit(1)
        }
        .font(.subheadline)
        .foregroundStyle(done ? SumlineAppearance.ink : SumlineAppearance.inkSecondary)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(SumlineAppearance.sidebar, in: Capsule())
        .overlay(Capsule().strokeBorder(SumlineAppearance.hairline))
    }

    @ViewBuilder
    private var note: some View {
        let rows = rows
        VStack(alignment: .leading, spacing: 6) {
            if rows.isEmpty {
                Text("An empty note, ready for your first line.")
                    .foregroundStyle(SumlineAppearance.inkSecondary)
            }
            ForEach(rows) { row in
                if row.isBlank {
                    Spacer().frame(height: 8)
                } else if row.isHeading {
                    Text(row.source)
                        .font(.system(.title3, design: .serif).weight(.semibold))
                        .padding(.top, row.id == 0 ? 0 : 4)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(row.source)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(row.result ?? "")
                            .foregroundStyle(SumlineAppearance.result)
                            .fontWeight(.medium)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: Self.resultWidth, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .font(.system(.body).monospacedDigit())
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        // The results column, split off by a hairline like the editor's.
        .background(alignment: .trailing) {
            Rectangle()
                .fill(SumlineAppearance.sidebar.opacity(0.5))
                .frame(width: Self.resultWidth + 32)
                .overlay(alignment: .leading) { Rectangle().fill(SumlineAppearance.hairline).frame(width: 1) }
                .opacity(rows.isEmpty ? 0 : 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(SumlineAppearance.hairline))
    }
}

/// Lays chips out left to right, wrapping to a new line when the row is full.
private struct FlowLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let frames = frames(for: subviews, width: proposal.width ?? .infinity)
        return CGSize(width: frames.map(\.maxX).max() ?? 0, height: frames.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, frames(for: subviews, width: bounds.width)) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(for subviews: Subviews, width: CGFloat) -> [CGRect] {
        var frames: [CGRect] = []
        var point = CGPoint.zero
        var lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if point.x > 0, point.x + size.width > width {
                point = CGPoint(x: 0, y: point.y + lineHeight + spacing)
                lineHeight = 0
            }
            frames.append(CGRect(origin: point, size: size))
            point.x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
        return frames
    }
}
