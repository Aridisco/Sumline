import SwiftUI

/// A template drawn the way the note will look: editor token colors, serif headings, results in the clay column.
struct TemplatePreviewView: View {
    let title: String
    let summary: String
    let badges: [String]
    /// The text to evaluate; nil draws an empty note.
    let text: String?
    @Environment(CurrencyRateStore.self) private var rates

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
            VStack(alignment: .leading, spacing: 18) {
                header
                note
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(SumlineAppearance.canvas)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Preview")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.title, design: .serif).weight(.semibold))
            if summary.isEmpty == false {
                Text(summary).foregroundStyle(SumlineAppearance.inkSecondary)
            }
            if badges.isEmpty == false {
                HStack(spacing: 6) {
                    ForEach(badges, id: \.self) { badge in
                        Text(badge)
                            .font(.caption)
                            .foregroundStyle(SumlineAppearance.inkSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(SumlineAppearance.sidebar, in: Capsule())
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var note: some View {
        let rows = rows
        VStack(alignment: .leading, spacing: 5) {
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
                        .padding(.top, 4)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 16) {
                        Text(row.source).frame(maxWidth: .infinity, alignment: .leading)
                        if let result = row.result {
                            Text(result).foregroundStyle(SumlineAppearance.result).fontWeight(.medium)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .font(.system(.body).monospacedDigit())
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(SumlineAppearance.hairline))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }
}
