import Foundation
import WidgetKit

enum NoteWidgetPublisher {
    static func snapshot(notes: [Note], rates: CurrencyRates, precision: Int, notation: NumberNotation) -> WidgetSnapshot? {
        let ordered = notes.sorted {
            if $0.pinned != $1.pinned { return $0.pinned }
            return $0.modifiedAt > $1.modifiedAt
        }
        let engine = CalculatorEngine(rates: rates)
        for note in ordered {
            let lines = engine.evaluate(document: note.text)
            guard let headline = NoteVariables.headline(of: lines),
                  let total = display(headline, rates: rates, precision: precision, notation: notation) else { continue }
            let rows = lines.compactMap { line -> WidgetSnapshot.Row? in
                guard line.id != headline.id,
                      let value = display(line, rates: rates, precision: precision, notation: notation) else { return nil }
                let label = SyntaxHighlighter.label(of: line.source)
                    ?? NoteVariables.assignedName(in: line.source)?.replacingOccurrences(of: "_", with: " ")
                    ?? SyntaxHighlighter.body(of: line.source).trimmingCharacters(in: .whitespaces)
                return .init(label: label, result: value)
            }
            return WidgetSnapshot(noteID: note.id, title: note.title, total: total, rows: Array(rows.suffix(3)))
        }
        return nil
    }

    static func publish(notes: [Note], rates: CurrencyRates, precision: Int, notation: NumberNotation) {
        guard let file = WidgetSnapshot.fileURL else { return }
        let snapshot = snapshot(notes: notes, rates: rates, precision: precision, notation: notation)
        if let stored = try? Data(contentsOf: file) {
            if snapshot == nil && stored == Data("null".utf8) { return }
            if let previous = try? JSONDecoder().decode(WidgetSnapshot.self, from: stored),
               previous == snapshot { return }
        }
        do {
            try JSONEncoder().encode(snapshot).write(to: file, options: .atomic)
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
        } catch {
            // Keep the previous snapshot when the group is unavailable or the atomic write fails.
        }
    }

    private static func display(_ line: CalculationLine, rates: CurrencyRates, precision: Int, notation: NumberNotation) -> String? {
        guard let value = line.formattedResult(precision: precision, notation: notation) else { return nil }
        return line.result?.usedRates == true && rates.isStale ? "≈ \(value)" : value
    }
}
