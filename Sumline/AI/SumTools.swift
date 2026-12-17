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

    /// The Sumline icon (24 grid, the logo dash as the bar) in Assets.xcassets.
    var iconName: String {
        switch self {
        case .fixAll: "IconFix"
        case .tidyUp: "IconTidy"
        case .explain: "IconExplain"
        case .titleAndTags: "IconTags"
        case .describe: "IconSuggest"
        }
    }
    /// Fix All also works with Sumline's own rules; the others need the model.
    var needsModel: Bool { self != .fixAll }
}

/// A rewrite of the note shown in the editor, not yet applied. `changedLines` are indices into `text`.
nonisolated struct SumToolsPreview: Equatable, Sendable {
    /// What Apply writes: the note with every change that was not dropped.
    var text: String
    var changedLines: Set<Int>
    /// The proposal as SumTools made it, before any Keep or Drop. Nil until the first decision.
    var proposal: String? = nil
    /// Changes (indices into `SumToolsReview.hunks` of the full proposal) kept or dropped one by one (sheet S3 · F, G).
    var kept: Set<Int> = []
    var dropped: Set<Int> = []
    /// The change under review.
    var focus = 0
    /// The note with the kept changes already in: the editor compares against it, so only undecided changes stay marked.
    var base: String? = nil

    /// The review the editor shows: undecided changes only.
    func review(of note: String) -> SumToolsReview { SumToolsReview(from: base ?? note, to: text) }

    /// Every change SumTools proposed, decided or not.
    func fullReview(of note: String) -> SumToolsReview { SumToolsReview(from: note, to: proposal ?? text) }

    /// The changes still waiting for Keep or Drop, in note order.
    func pending(in note: String) -> [Int] {
        fullReview(of: note).hunks.indices.filter { kept.contains($0) == false && dropped.contains($0) == false }
    }

    /// Keeps or drops one change; the focus moves to the next undecided one.
    mutating func decide(_ hunk: Int, keep: Bool, note: String) {
        if proposal == nil { proposal = text }
        let full = fullReview(of: note)
        if keep { kept.insert(hunk) } else { dropped.insert(hunk) }
        base = full.text(applying: kept)
        text = full.text(applying: Set(full.hunks.indices).subtracting(dropped))
        let waiting = pending(in: note)
        focus = waiting.first { $0 > hunk } ?? waiting.first ?? focus
    }

    /// Moves the focus to the previous or next undecided change.
    mutating func step(_ offset: Int, note: String) {
        let waiting = pending(in: note)
        guard let index = waiting.firstIndex(of: focus) ?? waiting.indices.first else { return }
        focus = waiting[min(max(index + offset, 0), waiting.count - 1)]
    }
}

/// A preview laid out for review, as the editor shows it: every removed line just above the lines that replace it.
nonisolated struct SumToolsReview: Equatable, Sendable {
    enum Kind: Sendable { case same, removed, added }

    struct Row: Equatable, Sendable {
        let kind: Kind
        let text: String
        /// The line in the old text for a removed row, in the new text otherwise.
        let line: Int
    }

    private(set) var rows: [Row] = []
    /// Removed lines paired with a line that replaces them.
    private(set) var fixed = 0
    private(set) var added = 0
    private(set) var removed = 0

    var text: String { rows.map(\.text).joined(separator: "\n") }

    /// One change: a run of removed and added rows between unchanged ones.
    var hunks: [Range<Int>] {
        var result: [Range<Int>] = []
        var start: Int?
        for (index, row) in rows.enumerated() {
            if row.kind == .same {
                if let first = start { result.append(first..<index); start = nil }
            } else if start == nil {
                start = index
            }
        }
        if let first = start { result.append(first..<rows.count) }
        return result
    }

    /// The note with only the chosen changes made: the others keep their old lines.
    func text(applying chosen: Set<Int>) -> String {
        var output: [String] = []
        var hunkIndex = 0
        let ranges = hunks
        var index = 0
        while index < rows.count {
            if hunkIndex < ranges.count, ranges[hunkIndex].lowerBound == index {
                let take: SumToolsReview.Kind = chosen.contains(hunkIndex) ? .added : .removed
                output += rows[ranges[hunkIndex]].filter { $0.kind == take }.map(\.text)
                index = ranges[hunkIndex].upperBound
                hunkIndex += 1
            } else {
                output.append(rows[index].text)
                index += 1
            }
        }
        return output.joined(separator: "\n")
    }
    var changes: Int { fixed + added + removed }

    /// The removed rows in `text`, as UTF-16 ranges (the text view's units).
    var removedRanges: [NSRange] {
        var location = 0
        var ranges: [NSRange] = []
        for row in rows {
            let length = row.text.utf16.count
            if row.kind == .removed { ranges.append(NSRange(location: location, length: length)) }
            location += length + 1
        }
        return ranges
    }

    init(from old: String, to new: String) {
        let oldLines = old.components(separatedBy: "\n")
        let newLines = new.components(separatedBy: "\n")
        var gone = Set<Int>(), inserted = Set<Int>()
        for change in newLines.difference(from: oldLines) {
            switch change {
            case .remove(let offset, _, _): gone.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var i = 0, j = 0
        while i < oldLines.count || j < newLines.count {
            let firstGone = i, firstAdded = j
            while gone.contains(i) { rows.append(Row(kind: .removed, text: oldLines[i], line: i)); i += 1 }
            while inserted.contains(j) { rows.append(Row(kind: .added, text: newLines[j], line: j)); j += 1 }
            let paired = min(i - firstGone, j - firstAdded)
            fixed += paired
            removed += i - firstGone - paired
            added += j - firstAdded - paired
            if i == firstGone, j == firstAdded {
                guard j < newLines.count else { break }
                rows.append(Row(kind: .same, text: newLines[j], line: j))
                i += 1; j += 1
            }
        }
    }

    /// One result per row, with the row as its id: removed rows keep the result they had, the others show the new one.
    func lines(old: [CalculationLine], new: [CalculationLine]) -> [CalculationLine] {
        rows.enumerated().map { index, row in
            let source = row.kind == .removed ? old : new
            guard source.indices.contains(row.line) else { return CalculationLine(id: index, source: row.text, result: nil, message: nil) }
            let line = source[row.line]
            return CalculationLine(id: index, source: line.source, result: line.result, message: line.message)
        }
    }

    /// What the note adds up to: its last total line (`sum`, `total`, …), else the last line it ends on.
    /// Nil when that line fails, so a broken total is never stood in for by an earlier result.
    static func total(of lines: [CalculationLine]) -> CalculationLine? {
        let calculations = lines.filter { line in
            let source = line.source.trimmingCharacters(in: .whitespaces)
            return source.isEmpty == false && source.hasPrefix("#") == false && source.hasPrefix("//") == false
        }
        let total = calculations.last { NoteVariables.isAggregate($0.source) } ?? calculations.last
        return total?.result == nil ? nil : total
    }
}

nonisolated enum SumToolsError: LocalizedError {
    /// Tidy Up would have changed these results: the lines (from 0) of the note whose result no longer appears.
    /// Empty when the rewrite was refused for another reason, such as new errors.
    case resultsChanged(lines: [Int])

    var errorDescription: String? {
        switch self {
        case .resultsChanged: "Tidy Up would have changed some results, so the note was left as it is."
        }
    }
}

extension SumlineAIService {
    /// Repairs every broken or odd-unit line, top to bottom: Sumline's rules first, then the model.
    /// Lines that only depend on a broken one heal once that one is fixed, so they are skipped.
    /// `progress` gets the line being read (from 0) and the line count, so the panel and the editor can show where it is.
    /// `only` limits the repair to those lines: the Fix chip on an error line repairs that line alone (sheet S2 · A).
    func fixAll(document: String, only: Set<Int>? = nil, progress: @escaping @MainActor @Sendable (Int, Int) -> Void = { _, _ in }) async throws -> SumToolsPreview? {
        let engine = CalculatorEngine()
        var sources = document.components(separatedBy: .newlines)
        var changed = Set<Int>()
        for index in sources.indices {
            if let only, only.contains(index) == false { continue }
            await progress(index, sources.count)
            #if DEBUG
            // UI tests: hold each line long enough to capture the working state.
            if UserDefaults.standard.bool(forKey: "uiTestSlowSumTools") { try await Task.sleep(for: .milliseconds(900)) }
            #endif
            let text = sources.joined(separator: "\n")
            let lines = engine.evaluate(document: text)
            let line = lines[index]
            guard line.needsRewrite || line.isRootError else { continue }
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
        guard Self.preservesResults(of: before, in: after) else {
            throw SumToolsError.resultsChanged(lines: Self.lostResultLines(of: before, in: after))
        }
        let old = Set(document.components(separatedBy: .newlines))
        let changed = Set(after.indices.filter { old.contains(after[$0]) == false })
        return changed.isEmpty ? nil : SumToolsPreview(text: after.joined(separator: "\n"), changedLines: changed)
    }

    /// Every old result still appears (as many times), and there are no new errors.
    nonisolated static func preservesResults(of before: [CalculationLine], in after: [String]) -> Bool {
        let evaluated = CalculatorEngine().evaluate(document: after.joined(separator: "\n"))
        guard evaluated.filter({ $0.message != nil }).count <= before.filter({ $0.message != nil }).count else { return false }
        return lostResultLines(of: before, in: after).isEmpty
    }

    /// The lines of the old note whose result is missing from the rewrite, in note order: what "Show which" marks.
    nonisolated static func lostResultLines(of before: [CalculationLine], in after: [String]) -> [Int] {
        var remaining = CalculatorEngine().evaluate(document: after.joined(separator: "\n")).compactMap(\.displayResult)
        var lost: [Int] = []
        for (index, line) in before.enumerated() {
            guard let value = line.displayResult else { continue }
            if let match = remaining.firstIndex(of: value) { remaining.remove(at: match) } else { lost.append(index) }
        }
        return lost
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
