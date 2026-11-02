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

nonisolated enum SumlineWorkflow: String, CaseIterable, Identifiable, Sendable {
    case budget = "Budget", quote = "Quote", travel = "Travel", freelance = "Freelance", css = "CSS/design", cooking = "Cooking"
    var id: String { rawValue }

    var guidance: String {
        switch self {
        case .budget: "Prefer monthly items, totals and an explicit currency."
        case .quote: "Use explicit quantity, unit price, tax and discount."
        case .travel: "Keep currency, duration and time zone explicit."
        case .freelance: "Use separate hours, rate, taxes and total."
        case .css: "Use px, rem, percentages and verifiable CSS formulas."
        case .cooking: "Use weight, volume, servings and cooking conversions."
        }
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
    var continuation: String
    var source: SumlineProposal.Source
}
