import Foundation
import FoundationModels

/// The tools in the SumTools popover. All of them work on the whole note.
nonisolated enum SumTool: String, CaseIterable, Identifiable, Sendable {
    case fixAll, tidyUp, explain, titleAndTags, describe

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fixAll: "Fix All"
        case .tidyUp: "Tidy Up"
        case .explain: "Explain"
        case .titleAndTags: "Title & Tags"
        case .describe: "Describe your change"
        }
    }

    var systemImage: String {
        switch self {
        case .fixAll: "checkmark.circle"
        case .tidyUp: "text.line.first.and.arrowtriangle.forward"
        case .explain: "text.magnifyingglass"
        case .titleAndTags: "tag"
        case .describe: "pencil.and.outline"
        }
    }

    /// Fix All also works with Sumline's own rules; the others need the model.
    var needsModel: Bool { self != .fixAll }
}

/// A rewrite of the note shown in the editor, not yet applied. `changedLines` are indices into `text`.
nonisolated struct SumToolsPreview: Equatable, Sendable {
    var text: String
    var changedLines: Set<Int>
}

nonisolated enum SumToolsError: LocalizedError {
    case resultsChanged

    var errorDescription: String? {
        switch self {
        case .resultsChanged: "Tidy Up would have changed some results, so the note was left as it is."
        }
    }
}

extension SumlineAIService {
    /// Repairs every broken or odd-unit line, top to bottom: Sumline's rules first, then the model.
    /// Lines that only depend on a broken one heal once that one is fixed, so they are skipped.
    func fixAll(document: String) async throws -> SumToolsPreview? {
        let engine = CalculatorEngine()
        var sources = document.components(separatedBy: .newlines)
        var changed = Set<Int>()
        for index in sources.indices {
            let text = sources.joined(separator: "\n")
            let lines = engine.evaluate(document: text)
            let line = lines[index]
            let isRootError = line.message.map { $0.hasPrefix("Depends on") == false } ?? false
            guard line.needsRewrite || isRootError else { continue }
            let proposal = try await correct(line: line, document: SumlineDocumentSnapshot(text: text, lines: lines, noteTitle: ""))
            if let fix = proposal.lines.first, fix != line.source {
                sources[index] = fix
                changed.insert(index)
            }
        }
        return changed.isEmpty ? nil : SumToolsPreview(text: sources.joined(separator: "\n"), changedLines: changed)
    }

    /// Rewrites the note more clearly. Rejected unless every result the note already had is still there.
    func tidyUp(document: String) async throws -> SumToolsPreview? {
        let before = CalculatorEngine().evaluate(document: document)
        let session = LanguageModelSession(
            model: .default,
            instructions: "You tidy Sumline calculation notes. Keep every calculation and its value. You may rename variables consistently, make units explicit, and add # headings and a total line. Return the complete note, one line per item, without results."
        )
        let response = try await session.respond(
            to: "Note (line: source => result):\n\(Self.context(of: before, around: 0))",
            generating: SumlineGeneratedProposal.self
        )
        try Task.checkCancellation()
        let after = response.content.lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.contains(where: \.isNewline) == false }
        guard Self.preservesResults(of: before, in: after) else { throw SumToolsError.resultsChanged }
        let old = Set(document.components(separatedBy: .newlines))
        let changed = Set(after.indices.filter { old.contains(after[$0]) == false })
        return changed.isEmpty ? nil : SumToolsPreview(text: after.joined(separator: "\n"), changedLines: changed)
    }

    /// Every old result still appears (as many times), and there are no new errors.
    nonisolated static func preservesResults(of before: [CalculationLine], in after: [String]) -> Bool {
        let evaluated = CalculatorEngine().evaluate(document: after.joined(separator: "\n"))
        guard evaluated.filter({ $0.message != nil }).count <= before.filter({ $0.message != nil }).count else { return false }
        var remaining = evaluated.compactMap(\.displayResult)
        for value in before.compactMap(\.displayResult) {
            guard let match = remaining.firstIndex(of: value) else { return false }
            remaining.remove(at: match)
        }
        return true
    }

    /// Two to four plain sentences on what the note works out, from the engine's results only.
    func explainNote(document: String) async throws -> String {
        let lines = CalculatorEngine().evaluate(document: document)
        let session = LanguageModelSession(
            model: .default,
            instructions: "Explain in plain words, in two to four short sentences, what a Sumline calculation note works out. Use only the supplied lines and results; do not calculate anything new."
        )
        return try await session.respond(to: Self.context(of: lines, around: 0)).content
    }

    /// "Describe your change": the model writes new lines, appended to the note after the engine checks them.
    func describeChange(_ request: String, document: String) async throws -> SumToolsPreview? {
        let lines = CalculatorEngine().evaluate(document: document)
        let proposal = try await propose(
            request: "Write Sumline lines that do this to the note: \(request)\nNote (line: source => result):\n\(Self.context(of: lines, around: lines.count - 1))",
            document: SumlineDocumentSnapshot(text: document, lines: lines, noteTitle: "")
        )
        guard proposal.source == .onDevice, proposal.lines.isEmpty == false else { return nil }
        let base = document.isEmpty ? [] : document.components(separatedBy: .newlines)
        let text = (base + proposal.lines).joined(separator: "\n")
        return SumToolsPreview(text: text, changedLines: Set(base.count..<(base.count + proposal.lines.count)))
    }
}
