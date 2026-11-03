import Foundation
import FoundationModels

nonisolated protocol SumlineAIProviding: Sendable {
    func availability() -> SumlineAIAvailability
    func propose(request: String, workflow: SumlineWorkflow, document: SumlineDocumentSnapshot) async throws -> SumlineProposal
    func explain(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineExplanation
    func correct(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineProposal
    func metadata(for text: String) async throws -> SumlineNoteMetadata
    func predictCompletion(for document: String) async throws -> SumlinePrediction?
}

actor SumlineAIService: SumlineAIProviding {
    private let engine = CalculatorEngine()

    nonisolated func availability() -> SumlineAIAvailability {
        let model = SystemLanguageModel.default
        guard model.supportsLocale(.current) else { return .unavailable("The current language is not supported by the on-device model.") }
        switch model.availability {
        case .available: return .available
        case .unavailable(.deviceNotEligible): return .unavailable("This Mac does not support Apple Intelligence.")
        case .unavailable(.appleIntelligenceNotEnabled): return .unavailable("Apple Intelligence is turned off.")
        case .unavailable(.modelNotReady): return .unavailable("The Apple model is not ready yet.")
        @unknown default: return .unavailable("The on-device model is not available.")
        }
    }

    func propose(request: String, workflow: SumlineWorkflow, document: SumlineDocumentSnapshot) async throws -> SumlineProposal {
        guard availability() == .available else { return Self.fallbackProposal(request: request, workflow: workflow) }
        try Task.checkCancellation()
        let session = LanguageModelSession(
            model: .default,
            tools: [SumlineDocumentTool(snapshot: document), SumlineCalculationTool()],
            instructions: "You assist Sumline, a deterministic calculator. \(workflow.guidance) Convert a request into source lines only. Never state calculated results. Use tools for facts, do not invent variables, units, dates, or values. The user must review before insertion."
        )
        let response = try await session.respond(to: request, generating: SumlineGeneratedProposal.self)
        try Task.checkCancellation()
        return Self.validate(
            SumlineProposal(lines: response.content.lines, rationale: response.content.rationale, source: .onDevice),
            against: document.text
        )
    }

    func explain(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineExplanation {
        let result = line.displayResult ?? "none"
        let diagnostic = line.message ?? "none"
        let facts = "Source: \(line.source)\nDeterministic result: \(result)\nDiagnostic: \(diagnostic)\nDocument:\n\(document.text)"
        let groundedSteps = engine.explanationSteps(for: line, in: document.lines)
        guard availability() == .available else {
            return SumlineExplanation(summary: line.message ?? "Result computed by Sumline’s deterministic engine.", steps: groundedSteps, source: .localFallback)
        }
        let session = LanguageModelSession(model: .default, tools: [SumlineDocumentTool(snapshot: document)], instructions: "Explain only supplied deterministic facts. Do not calculate or invent dependencies.")
        let response = try await session.respond(to: facts, generating: SumlineGeneratedExplanation.self)
        return SumlineExplanation(summary: response.content.summary, steps: groundedSteps, source: .onDevice)
    }

    func correct(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineProposal {
        guard let message = line.message else { return SumlineProposal(lines: [line.source], rationale: "This line has no error.", source: .localFallback) }
        let preceding = document.lines.filter { $0.id < line.id }.map(\.source).joined(separator: "\n")
        if let fix = Self.localFix(for: line.source, after: preceding) {
            return SumlineProposal(lines: [fix], rationale: message, source: .localFallback)
        }
        guard availability() == .available else { return SumlineProposal(lines: [], rationale: message, source: .localFallback) }
        // The diagnostic now names the problem ("Missing a number after +."), so the model doesn't have to guess it.
        let proposal = try await propose(request: "Propose one corrected Sumline line for this source without changing it automatically. Source: \(line.source). Deterministic diagnostic: \(message)", workflow: .budget, document: document)
        // When no proposed line survives validation, the model's rationale is unreliable: show the engine's diagnostic.
        return proposal.lines.isEmpty
            ? SumlineProposal(lines: [], rationale: message, source: proposal.source)
            : SumlineProposal(lines: Array(proposal.lines.prefix(1)), rationale: proposal.rationale, source: proposal.source)
    }

    /// Fixes with one obvious answer, made without the model: `per person =` → `per_person =`, a trailing operator, unclosed parentheses.
    /// A candidate is offered only if the engine computes it after the lines that precede it.
    nonisolated static func localFix(for source: String, after preceding: String) -> String? {
        let line = source.trimmingCharacters(in: .whitespaces)
        var candidates: [String] = []
        if let equal = line.firstIndex(of: "=") {
            let name = line[..<equal].trimmingCharacters(in: .whitespaces)
            if name.contains(" ") {
                candidates.append(name.split(separator: " ").joined(separator: "_") + " =" + line[line.index(after: equal)...])
            }
        }
        let withoutTrailingOperator = line.replacingOccurrences(of: #"\s*[-+*/^]\s*$"#, with: "", options: .regularExpression)
        if withoutTrailingOperator != line { candidates.append(withoutTrailingOperator) }
        let unclosed = line.filter { $0 == "(" }.count - line.filter { $0 == ")" }.count
        if unclosed > 0 { candidates.append(line + String(repeating: ")", count: unclosed)) }
        let engine = CalculatorEngine()
        return candidates.first { candidate in
            let evaluated = engine.evaluate(document: preceding.isEmpty ? candidate : preceding + "\n" + candidate).last
            return evaluated?.result != nil && evaluated?.message == nil
        }
    }

    func metadata(for text: String) async throws -> SumlineNoteMetadata {
        guard availability() == .available else { return Self.fallbackMetadata(for: text) }
        let session = LanguageModelSession(model: .default, instructions: "Create metadata for a local Sumline calculation note. Do not infer sensitive facts not present in the note.")
        let response = try await session.respond(to: text, generating: SumlineGeneratedNoteMetadata.self)
        return SumlineNoteMetadata(title: response.content.title, summary: response.content.summary, tags: Array(response.content.tags.prefix(5)))
    }

    func predictCompletion(for document: String) async throws -> SumlinePrediction? {
        guard availability() == .available else { return nil }
        let currentLine = document.split(separator: "\n", omittingEmptySubsequences: false).last.map(String.init) ?? ""
        guard currentLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false else { return nil }
        let session = LanguageModelSession(
            model: .default,
            instructions: "Suggest exactly one conservative suffix for the unfinished Sumline line. Never repeat existing text, add a newline, produce a result, or guess values. Return confidence below 0.8 if uncertain."
        )
        let response = try await session.respond(to: "Current line: \(currentLine)", generating: SumlineGeneratedCompletion.self)
        try Task.checkCancellation()
        let completion = response.content.continuation.trimmingCharacters(in: .newlines)
        guard response.content.confidence >= 0.8,
              SumlinePredictionRules.isSafe(completion, after: currentLine),
              SumlinePredictionRules.isDeterministicallyValid(completion, for: document) else { return nil }
        return SumlinePrediction(continuation: completion, source: .onDevice)
    }

    nonisolated static func validate(_ proposal: SumlineProposal, against existingDocument: String = "") -> SumlineProposal {
        let engine = CalculatorEngine()
        let lines = proposal.lines.compactMap { raw -> String? in
            guard raw.contains(where: { $0.isNewline }) == false else { return nil }
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return line.isEmpty ? nil : line
        }
        var safe: [String] = []
        for line in lines {
            let generated = (safe + [line]).joined(separator: "\n")
            let candidate = existingDocument.isEmpty ? generated : existingDocument + "\n" + generated
            guard let evaluated = engine.evaluate(document: candidate).last else { continue }
            if evaluated.result != nil || line.hasPrefix("#") || line.hasPrefix("//") {
                safe.append(line)
            }
        }
        return SumlineProposal(lines: safe, rationale: proposal.rationale, source: proposal.source)
    }

    nonisolated static func fallbackProposal(request: String, workflow: SumlineWorkflow) -> SumlineProposal {
        return SumlineProposal(lines: ["# \(workflow.rawValue)", "// \(request)"], rationale: "Apple Intelligence is not available: the request was kept as a local draft, without interpreting or calculating it.", source: .localFallback)
    }

    nonisolated static func fallbackMetadata(for text: String) -> SumlineNoteMetadata {
        let meaningful = text.split(whereSeparator: { $0.isNewline }).map(String.init).first { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let title = meaningful.map { $0.hasPrefix("#") ? String($0.dropFirst()).trimmingCharacters(in: .whitespaces) : String($0.prefix(40)) } ?? "Untitled Calculation"
        let tags = ["calculation"] + (text.localizedCaseInsensitiveContains("EUR") || text.contains("$") ? ["currency"] : [])
        return SumlineNoteMetadata(title: title, summary: String(text.prefix(100)), tags: tags)
    }
}

nonisolated enum SumlinePredictionRules {
    static func isSafe(_ continuation: String, after line: String) -> Bool {
        let trimmed = continuation.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty == false && continuation.count <= 48 && continuation.contains("\n") == false && line.hasSuffix(continuation) == false
    }

    static func isDeterministicallyValid(_ continuation: String, for document: String) -> Bool {
        guard continuation.contains("\n") == false else { return false }
        let candidate = document + continuation
        guard let line = CalculatorEngine().evaluate(document: candidate).last else { return false }
        return line.result != nil && line.message == nil
    }
}
