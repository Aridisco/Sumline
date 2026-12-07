import Foundation

/// A note to start from. `{{Name}}` marks a field the gallery asks for before creating the note.
nonisolated struct SumlineTemplate: Codable, Identifiable, Equatable, Sendable {
    enum Category: String, Codable, CaseIterable, Sendable {
        case personalFinance, work, travel, everyday, mine

        var title: String {
            switch self {
            case .personalFinance: "Personal finance"
            case .work: "Work and freelance"
            case .travel: "Travel and conversions"
            case .everyday: "Kitchen, fitness, study"
            case .mine: "My Templates"
            }
        }

        /// An image in the Sumline icon set.
        var icon: String {
            switch self {
            case .personalFinance: "IconMoney"
            case .work: "IconWork"
            case .travel: "IconTravel"
            case .everyday: "IconKitchen"
            case .mine: "IconTemplate"
            }
        }
    }

    var id: String
    var title: String
    var summary: String
    var category: Category
    var text: String
    /// Values for the gallery preview (and, for built-ins, the engine test). Never a field's default.
    var example: [String: String]?

    /// Built-in templates come from the bundle; the user's own are always under My Templates.
    var isBuiltIn: Bool { category != .mine }

    /// What the gallery previews: the example filled in, or the raw text when there is none.
    var previewText: String {
        example.flatMap { TemplateFiller.fill(text, with: $0) } ?? text
    }
}

nonisolated enum TemplateFiller {
    private static var placeholder: Regex<(Substring, Substring)> { /\{\{([^{}\n]+)\}\}/ }

    /// Field names in the order they first appear, each once.
    static func placeholders(in text: String) -> [String] {
        var seen = Set<String>()
        return text.matches(of: placeholder).compactMap { match in
            let name = match.1.trimmingCharacters(in: .whitespaces)
            return seen.insert(name).inserted ? name : nil
        }
    }

    /// A field already appears on the receipt. An expression that computes from it still needs a result row.
    static func isInputAssignment(_ line: String) -> Bool {
        guard line.contains("{{"), NoteVariables.assignedName(in: line) != nil else { return false }
        let body = SyntaxHighlighter.body(of: line)
        guard let equals = body.firstIndex(of: "=") else { return false }
        let value = body[body.index(after: equals)...]
        guard let field = value.firstMatch(of: placeholder) else { return false }
        let prefix = value[..<field.range.lowerBound].trimmingCharacters(in: .whitespaces)
        let suffix = value[field.range.upperBound...].trimmingCharacters(in: .whitespaces)
        if prefix.isEmpty { return suffix.isEmpty || suffix == "%" || UnitExpression.parse(suffix) != nil }
        return suffix.isEmpty && UnitIdentifier.parse(prefix)?.family == .currency
    }

    /// nil while any field is missing or blank, so no note is ever created with a `{{…}}` left in it.
    static func fill(_ text: String, with values: [String: String]) -> String? {
        let clean = values.mapValues { $0.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces) }
        guard placeholders(in: text).allSatisfy({ clean[$0]?.isEmpty == false }) else { return nil }
        return text.replacing(placeholder) { match in clean[match.1.trimmingCharacters(in: .whitespaces)] ?? "" }
    }
}

/// What a template's receipt lists under its fields: the lines that compute something, with a readable label.
/// Input lines (`Bill = {{Bill}}`) are left out, since their fields sit right above.
nonisolated enum TemplateReceipt {
    struct Row: Equatable, Identifiable {
        enum Kind: Equatable { case heading, result, total }
        let id: Int
        let kind: Kind
        let label: String
        let value: String?
    }

    static func rows(template: String, lines: [CalculationLine], precision: Int, notation: NumberNotation = .standard) -> [Row] {
        let raw = template.components(separatedBy: .newlines)
        let visibleLines = lines.filter { line in
            let original = raw.indices.contains(line.id) ? raw[line.id] : line.source
            return !TemplateFiller.isInputAssignment(original)
        }
        let total = NoteVariables.headline(of: visibleLines)?.id
        var rows: [Row] = []
        for line in visibleLines {
            let source = line.source.trimmingCharacters(in: .whitespaces)
            if source.hasPrefix("#") {
                // The first heading repeats the template's title.
                if line.id > 0 { rows.append(Row(id: line.id, kind: .heading, label: source.trimmingCharacters(in: CharacterSet(charactersIn: "# ")), value: nil)) }
            } else if let value = line.formattedResult(precision: precision, notation: notation) {
                let label = SyntaxHighlighter.label(of: source)
                    ?? NoteVariables.assignedName(in: source)?.replacingOccurrences(of: "_", with: " ")
                    ?? source
                rows.append(Row(id: line.id, kind: line.id == total ? .total : .result, label: label, value: value))
            }
        }
        // A heading with nothing under it (its lines were all inputs) says nothing on the receipt.
        return rows.enumerated().filter { index, row in
            row.kind != .heading || (rows.indices.contains(index + 1) && rows[index + 1].kind != .heading)
        }.map(\.element)
    }
}
