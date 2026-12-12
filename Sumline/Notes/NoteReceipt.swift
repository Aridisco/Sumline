import Foundation

/// One snapshot for the receipt preview, copied text and PDF.
nonisolated struct NoteReceipt {
    struct Row: Equatable {
        let label: String
        let value: String
    }

    let title: String
    let date: String
    let rows: [Row]
    let summary: [Row]

    init(note: Note, lines: [CalculationLine], precision: Int, notation: NumberNotation, ratesAreStale: Bool) {
        title = note.title
        date = note.modifiedAt.formatted(date: .long, time: .omitted)
        let headline = NoteVariables.headline(of: lines)?.id
        let results = lines.compactMap { line -> (id: Int, row: Row)? in
            guard let result = line.formattedResult(precision: precision, notation: notation) else { return nil }
            let label = SyntaxHighlighter.label(of: line.source)
                ?? NoteVariables.assignedName(in: line.source)?.replacingOccurrences(of: "_", with: " ")
                ?? SyntaxHighlighter.body(of: line.source).trimmingCharacters(in: .whitespaces)
            let value = ratesAreStale && line.result?.usedRates == true ? "≈ \(result)" : result
            return (line.id, Row(label: label, value: value))
        }
        let split = results.firstIndex { $0.id == headline } ?? results.endIndex
        rows = results[..<split].map(\.row)
        summary = results[split...].map(\.row)
    }

    var credit: String { String(localized: "Calculated with Sumline") }
    var emptyMessage: String { String(localized: "No calculated results.") }

    var plainText: String {
        var sections = [[title, date]]
        if rows.isEmpty && summary.isEmpty { sections.append([emptyMessage]) }
        for group in [rows, summary] where group.isEmpty == false {
            sections.append(group.map { "\($0.label)\t\($0.value)" })
        }
        sections.append([credit])
        return sections.map { $0.joined(separator: "\n") }.joined(separator: "\n\n")
    }
}
