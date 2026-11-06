import Foundation
import FoundationModels

nonisolated protocol SumlineAIProviding: Sendable {
    func availability() -> SumlineAIAvailability
    func propose(request: String, document: SumlineDocumentSnapshot) async throws -> SumlineProposal
    func explain(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineExplanation
    func correct(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineProposal
    func metadata(for text: String) async throws -> SumlineNoteMetadata
    func predictCompletion(for document: String, line: Int) async throws -> SumlinePrediction?
}

actor SumlineAIService: SumlineAIProviding {
    private let engine = CalculatorEngine()

    nonisolated func availability() -> SumlineAIAvailability {
        guard SumlineSettings.isAIEnabled else { return .unavailable("Apple Intelligence is off in Sumline Settings.") }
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

    func propose(request: String, document: SumlineDocumentSnapshot) async throws -> SumlineProposal {
        guard availability() == .available else { return Self.fallbackProposal(request: request) }
        try Task.checkCancellation()
        let session = LanguageModelSession(
            model: .default,
            tools: [SumlineDocumentTool(snapshot: document), SumlineCalculationTool()],
            instructions: "You assist Sumline, a deterministic calculator. Keep units, currencies, dates and time zones explicit. Convert a request into source lines only. Never state calculated results. Use tools for facts, do not invent variables, units, dates, or values. The user must review before insertion."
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
            return SumlineExplanation(summary: line.message ?? "Calculated by Sumline.", steps: groundedSteps, source: .localFallback)
        }
        let session = LanguageModelSession(model: .default, tools: [SumlineDocumentTool(snapshot: document)], instructions: "Explain only supplied deterministic facts. Do not calculate or invent dependencies.")
        let response = try await session.respond(to: facts, generating: SumlineGeneratedExplanation.self)
        return SumlineExplanation(summary: response.content.summary, steps: groundedSteps, source: .onDevice)
    }

    func correct(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineProposal {
        let suspicion = line.result.map { "The result unit \($0.units.displayName) multiplies a currency by another quantity; a \"/\" is probably missing." }
        guard let message = line.message ?? (line.needsRewrite ? suspicion : nil) else {
            return SumlineProposal(lines: [line.source], rationale: "This line has no error.", source: .localFallback)
        }
        let preceding = document.lines.filter { $0.id < line.id }.map(\.source).joined(separator: "\n")
        if let fix = Self.localFix(for: line.source, after: preceding) {
            return SumlineProposal(lines: [fix], rationale: message, source: .localFallback)
        }
        guard availability() == .available else { return SumlineProposal(lines: [], rationale: message, source: .localFallback) }
        // The diagnostic now names the problem ("Missing a number after +."), so the model doesn't have to guess it.
        let request = """
        Propose one corrected version of line \(line.id + 1) without changing it automatically. Read the whole note to understand what the user meant, and reuse its variable names and units. A price per quantity is written with a slash, like 0.08 EUR/km or 12 EUR/h.
        Line \(line.id + 1): \(line.source)
        Diagnostic: \(message)
        Note (line: source => result):
        \(Self.context(of: document.lines, around: line.id))
        """
        let proposal = try await propose(request: request, document: document)
        // A fix must compute cleanly, without suspicious units, and must not invent numbers the line didn't have.
        let fixes = proposal.lines.filter { Self.computesCleanly($0, after: preceding) && Self.addsNoNumbers($0, to: line.source) }
        // When no proposed line survives validation, the model's rationale is unreliable: show the engine's diagnostic.
        return fixes.isEmpty
            ? SumlineProposal(lines: [], rationale: message, source: proposal.source)
            : SumlineProposal(lines: Array(fixes.prefix(1)), rationale: proposal.rationale, source: proposal.source)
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
        let evaluated = CalculatorEngine().evaluate(document: preceding.isEmpty ? line : preceding + "\n" + line).last
        // `tickets + tic`: an unfinished name that only one variable above starts with.
        if let message = evaluated?.message, message.hasPrefix("Unknown variable: ") {
            let name = String(message.dropFirst("Unknown variable: ".count))
            let defined = preceding.components(separatedBy: .newlines).compactMap { source in
                source.firstMatch(of: /^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=/).map { String($0.1) }
            }
            let matches = Set(defined.filter { $0.count > name.count && $0.lowercased().hasPrefix(name.lowercased()) })
            if matches.count == 1, let full = matches.first, let pattern = try? Regex("\\b\(name)\\b") {
                candidates.append(line.replacing(pattern, with: full))
            }
        }
        // `450 km * 0.08 EUR` gives km·EUR: the price was meant per km, so write `0.08 EUR/km`.
        if let units = evaluated?.result?.units, units.isSuspicious {
            for currency in units.terms where currency.unit.family == .currency && currency.power == 1 {
                for other in units.terms where other.unit.family != .currency && other.power == 1 {
                    if let pattern = try? Regex("(?i)\\b\(currency.unit.rawValue)\\b"), let match = line.ranges(of: pattern).last {
                        candidates.append(String(line[..<match.upperBound]) + "/\(other.unit.displayName)" + line[match.upperBound...])
                    }
                }
            }
        }
        return candidates.first { computesCleanly($0, after: preceding) }
    }

    nonisolated static func addsNoNumbers(_ fix: String, to source: String) -> Bool {
        func numbers(_ text: String) -> [Double] {
            Tokenizer.tokenize(text).compactMap { if case let .number(value) = $0 { value } else { nil } }
        }
        let original = numbers(source)
        return numbers(fix).allSatisfy(original.contains)
    }

    nonisolated static func computesCleanly(_ line: String, after preceding: String) -> Bool {
        let evaluated = CalculatorEngine().evaluate(document: preceding.isEmpty ? line : preceding + "\n" + line).last
        return evaluated?.result != nil && evaluated?.message == nil && evaluated?.needsRewrite == false
    }

    /// The note as the model sees it: `n: source => result`. Long notes keep every assignment plus the lines near
    /// `index`, because the on-device model has a small context.
    nonisolated static func context(of lines: [CalculationLine], around index: Int) -> String {
        func describe(_ line: CalculationLine) -> String {
            "\(line.id + 1): \(line.source)" + ((line.displayResult ?? line.message).map { " => \($0)" } ?? "")
        }
        let all = lines.map(describe)
        guard all.joined(separator: "\n").count > 3_000 else { return all.joined(separator: "\n") }
        let nearby = (index - 15)...(index + 15)
        return lines.filter { nearby.contains($0.id) || $0.source.contains("=") }.map(describe).joined(separator: "\n")
    }

    func metadata(for text: String) async throws -> SumlineNoteMetadata {
        guard availability() == .available else { return Self.fallbackMetadata(for: text) }
        let session = LanguageModelSession(model: .default, instructions: "Create metadata for a local Sumline calculation note. Do not infer sensitive facts not present in the note.")
        let response = try await session.respond(to: text, generating: SumlineGeneratedNoteMetadata.self)
        return SumlineNoteMetadata(title: response.content.title, summary: response.content.summary, tags: Array(response.content.tags.prefix(5)))
    }

    /// Completes the line at `index` (the caret's line) using the whole note. The model goes first; the local rules
    /// (variable and unit names already in the note) answer when it is off or has nothing.
    func predictCompletion(for document: String, line index: Int) async throws -> SumlinePrediction? {
        let sources = document.components(separatedBy: .newlines)
        guard sources.indices.contains(index) else { return nil }
        let currentLine = sources[index]
        guard currentLine.trimmingCharacters(in: .whitespaces).isEmpty == false else { return nil }
        let ruleBased = SumlinePredictionRules.ruleCompletion(for: currentLine, in: sources, at: index)
            .map { SumlinePrediction(continuation: $0, source: .localFallback) }
        guard availability() == .available else { return ruleBased }
        let session = LanguageModelSession(
            model: .default,
            instructions: "Complete the unfinished line of a Sumline calculation note. Read the whole note to understand what the user is writing, and reuse its variable names and units. Return only the missing end of the line: never repeat its text, add a newline, write a result, or guess values. Return confidence below 0.6 if uncertain."
        )
        let note = Self.context(of: engine.evaluate(document: document), around: index)
        let response = try await session.respond(
            to: "Note (line: source => result):\n\(note)\n\nUnfinished line \(index + 1): \(currentLine)",
            generating: SumlineGeneratedCompletion.self
        )
        try Task.checkCancellation()
        let completion = response.content.continuation.trimmingCharacters(in: .newlines)
        guard response.content.confidence >= 0.6,
              SumlinePredictionRules.isSafe(completion, after: currentLine),
              SumlinePredictionRules.isDeterministicallyValid(completion, at: index, in: sources) else { return ruleBased }
        return SumlinePrediction(continuation: completion, source: .onDevice)
    }

    /// nil when nothing the model wrote calculates. Requires Apple Intelligence; the gallery hides the field without it.
    func generateTemplate(description: String) async throws -> SumlineTemplate? {
        guard availability() == .available else { return nil }
        try Task.checkCancellation()
        let session = LanguageModelSession(
            model: .default,
            instructions: "You write templates for Sumline, a deterministic calculator. Each line is one Sumline calculation, heading or // comment. Never state calculated results. Keep units and currencies explicit, in English."
        )
        let response = try await session.respond(to: description, generating: SumlineGeneratedTemplate.self)
        try Task.checkCancellation()
        let example = Dictionary(response.content.fields.map { ($0.name.trimmingCharacters(in: .whitespaces), $0.example) }) { first, _ in first }
        let lines = Self.validTemplateLines(response.content.lines, example: example)
        guard lines.contains(where: { $0.hasPrefix("#") == false && $0.hasPrefix("//") == false && $0.isEmpty == false }) else { return nil }
        let text = lines.joined(separator: "\n")
        let used = Set(TemplateFiller.placeholders(in: text))
        return SumlineTemplate(id: UUID().uuidString, title: response.content.title, summary: response.content.summary,
                               category: .mine, text: text, example: example.filter { used.contains($0.key) })
    }

    /// Like `validate`: a template line is kept only if, filled with the example, it calculates after the lines kept so far.
    nonisolated static func validTemplateLines(_ lines: [String], example: [String: String]) -> [String] {
        let engine = CalculatorEngine()
        var kept: [String] = []
        var filled: [String] = []
        for raw in lines where raw.contains(where: \.isNewline) == false {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard let filledLine = TemplateFiller.fill(line, with: example) else { continue }
            let keep = line.isEmpty || line.hasPrefix("#") || line.hasPrefix("//")
                || engine.evaluate(document: (filled + [filledLine]).joined(separator: "\n")).last?.result != nil
            if keep {
                kept.append(line)
                filled.append(filledLine)
            }
        }
        return kept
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

    nonisolated static func fallbackProposal(request: String) -> SumlineProposal {
        return SumlineProposal(lines: ["// \(request)"], rationale: "Apple Intelligence is off, so your request was added as a comment.", source: .localFallback)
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
        let sources = document.components(separatedBy: .newlines)
        return isDeterministicallyValid(continuation, at: sources.count - 1, in: sources)
    }

    /// The completed line must compute, without an error or suspicious units, in the context of the whole note.
    static func isDeterministicallyValid(_ continuation: String, at index: Int, in sources: [String]) -> Bool {
        guard continuation.contains(where: \.isNewline) == false, sources.indices.contains(index) else { return false }
        var candidate = sources
        candidate[index] += continuation
        let line = CalculatorEngine().evaluate(document: candidate.joined(separator: "\n"))[index]
        return line.result != nil && line.message == nil && line.needsRewrite == false
    }

    /// Without the model: finishes a name already in the note (`tot` → `al` for `total`).
    /// Only variables defined above the line count, since the engine reads top to bottom. Needs at least 2 typed letters.
    static func ruleCompletion(for line: String, in sources: [String], at index: Int) -> String? {
        guard let prefix = completionPrefix(of: line), let candidate = completionCandidates(for: line, in: sources, at: index).first else { return nil }
        return String(candidate.dropFirst(prefix.count))
    }

    /// The word the caret ends (`[A-Za-z_][A-Za-z0-9_]*`), at least 2 characters.
    static func completionPrefix(of line: String) -> String? {
        line.firstMatch(of: /[A-Za-z_][A-Za-z0-9_]*$/).map { String($0.output) }.flatMap { $0.count >= 2 ? $0 : nil }
    }

    /// Full names that continue the word at the end of `line`: variables first, then units already in the note,
    /// then functions (the note's own `f(x) = …` above the line, the Settings library, the built-in ones).
    /// Both the gray suggestion (the first one) and the completion list (all of them) read this.
    static func completionCandidates(for line: String, in sources: [String], at index: Int, functionLibrary: String = SumlineSettings.functionLibrary) -> [String] {
        guard let typed = completionPrefix(of: line) else { return [] }
        let prefix = typed.lowercased()
        var variables: [String] = []
        var units: [String] = []
        var functions: [String] = []
        for source in functionLibrary.components(separatedBy: .newlines) {
            if let definition = UserFunction.definition(in: CalculatorEngine.removingLabel(from: CalculatorEngine.calculableText(of: source))) { functions.append(definition.name) }
        }
        for (offset, source) in sources.enumerated() where offset != index {
            if offset < index, let definition = UserFunction.definition(in: CalculatorEngine.removingLabel(from: CalculatorEngine.calculableText(of: source))) {
                functions.insert(definition.name, at: 0)
            }
            if offset < index, let assignment = source.firstMatch(of: /^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=/) { variables.append(String(assignment.1)) }
            for token in Tokenizer.tokenize(CalculatorEngine.calculableText(of: source)) {
                if case let .identifier(name) = token, UnitIdentifier.parse(name) != nil { units.append(name) }
            }
        }
        var seen = Set<String>()
        return (variables + units + functions + MathFunction.names).filter { name in
            name.count > prefix.count && name.lowercased().hasPrefix(prefix) && seen.insert(name.lowercased()).inserted
        }
    }
}
