import Foundation
import FoundationModels

nonisolated enum SumlineAIAvailability: Equatable, Sendable {
    case available
    case unavailable(String)

    var message: String? {
        guard case let .unavailable(message) = self else { return nil }
        return message
    }
}

@Generable(description: "A reviewable Sumline calculation proposal. Never calculate results; provide only Sumline source lines.")
struct SumlineGeneratedProposal: Sendable {
    @Guide(description: "One valid Sumline source line per item. Do not include result values, Markdown, or commentary.")
    var lines: [String]
    var rationale: String
}

@Generable(description: "An explanation grounded only in supplied deterministic calculation facts.")
struct SumlineGeneratedExplanation: Sendable {
    var summary: String
    @Guide(description: "Short ordered steps. Do not introduce values or dependencies absent from the prompt.")
    var steps: [String]
}

@Generable(description: "Suggested metadata for a local Sumline note.")
struct SumlineGeneratedNoteMetadata: Sendable {
    var title: String
    var summary: String
    @Guide(description: "At most five concise tags.")
    var tags: [String]
}

@Generable(description: "A reusable Sumline note template. Values the user supplies are {{Field name}} placeholders.")
struct SumlineGeneratedTemplate: Sendable {
    @Guide(description: "A short title in English.")
    var title: String
    @Guide(description: "One sentence saying what the template calculates.")
    var summary: String
    @Guide(description: "Sumline source lines: '# Heading', 'Name = expression' (names without spaces), labels like 'Tax: Net * VAT', units and currencies, %, sum, subtotal, total. Put every user value in a placeholder, like 'Rent = {{Rent}}'. No results, no Markdown.")
    var lines: [String]
    @Guide(description: "One entry per placeholder used in the lines.")
    var fields: [SumlineGeneratedTemplateField]
}

@Generable(description: "A placeholder and a realistic example value for it.")
struct SumlineGeneratedTemplateField: Sendable {
    @Guide(description: "The name exactly as written between {{ and }}.")
    var name: String
    @Guide(description: "An example value with its unit or currency if it has one, like '950 EUR', '6.5' or '15'.")
    var example: String
}

@Generable(description: "A receipt extraction proposal that the user must review before saving.")
struct SumlineGeneratedReceipt: Sendable {
    var merchant: String
    var currency: String
    var subtotal: Double?
    var tax: Double?
    var total: Double?
    var items: [SumlineGeneratedReceiptItem]
}

@Generable(description: "A single receipt item.")
struct SumlineGeneratedReceiptItem: Sendable {
    var name: String
    var quantity: Double?
    var unitPrice: Double?
    var total: Double?
}

struct SumlineProposal: Equatable, Sendable {
    var lines: [String]
    var rationale: String
    var source: Source

    enum Source: String, Equatable, Sendable { case onDevice, localFallback }
}

struct SumlineExplanation: Equatable, Sendable {
    var summary: String
    var steps: [String]
    var source: SumlineProposal.Source
}

struct SumlineNoteMetadata: Codable, Equatable, Sendable {
    var title: String
    var summary: String
    var tags: [String]
    nonisolated static let empty = Self(title: "", summary: "", tags: [])
}

struct SumlineReceipt: Equatable, Sendable {
    struct Item: Equatable, Sendable { var name: String; var quantity: Double?; var unitPrice: Double?; var total: Double? }
    var merchant: String
    var currency: String
    var subtotal: Double?
    var tax: Double?
    var total: Double?
    var items: [Item]
}

struct SumlineDocumentSnapshot: Sendable {
    var text: String
    var lines: [CalculationLine]
    var noteTitle: String
}

@Generable(description: "A single, high-confidence completion for the current unfinished Sumline line.")
struct SumlineGeneratedCompletion: Sendable {
    @Guide(description: "Only the missing suffix. Maximum 48 characters. No Markdown and no calculation result.")
    var continuation: String
    @Guide(description: "A value from 0 to 1. Return below 0.8 when a useful completion is uncertain.")
    var confidence: Double
}

struct SumlinePrediction: Equatable, Sendable {
    /// The missing end of the line, or the whole new line when `replacesLine` is set.
    var continuation: String
    var source: SumlineProposal.Source
    /// A rewrite of the caret's line (`450 km * 0.08 EUR` → `450 km * 0.08 EUR/km`) rather than a completion.
    var replacesLine = false
}
