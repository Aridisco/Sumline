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

        var symbol: String {
            switch self {
            case .personalFinance: "banknote"
            case .work: "briefcase"
            case .travel: "airplane"
            case .everyday: "fork.knife"
            case .mine: "star"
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

    /// Its own glyph in the gallery, so a category doesn't read as a column of identical icons.
    var symbol: String {
        let symbols = ["monthly-budget": "chart.pie", "loan-payment": "building.columns", "tip-split": "person.2",
                       "quote-vat": "doc.text", "hourly-rate": "clock", "profit-margin": "chart.line.uptrend.xyaxis",
                       "trip-budget": "suitcase", "fuel-cost": "fuelpump", "time-zones": "globe",
                       "recipe-scaling": "scalemass", "recipe-cost": "cart", "calories-macros": "flame",
                       "grade-average": "graduationcap"]
        return symbols[id] ?? category.symbol
    }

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

    /// nil while any field is missing or blank, so no note is ever created with a `{{…}}` left in it.
    static func fill(_ text: String, with values: [String: String]) -> String? {
        let clean = values.mapValues { $0.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces) }
        guard placeholders(in: text).allSatisfy({ clean[$0]?.isEmpty == false }) else { return nil }
        return text.replacing(placeholder) { match in clean[match.1.trimmingCharacters(in: .whitespaces)] ?? "" }
    }
}
