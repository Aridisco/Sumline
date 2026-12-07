import Foundation

/// The variables a note defines and the lines that use them, read with the same scope rules as the editor's colors.
/// Feeds the inspector; it never evaluates anything (values come from the engine's `CalculationLine`s).
nonisolated struct NoteVariables: Equatable, Sendable {
    struct Definition: Equatable, Sendable {
        /// As typed on the defining line (`Rate`), while lookups ignore case.
        let name: String
        /// 0-based line, matching `CalculationLine.id`.
        let line: Int
    }

    /// In note order. A name assigned twice appears twice; `definition(of:at:)` picks the one in force.
    private(set) var definitions: [Definition] = []
    /// Lowercased name → lines that read it (its own defining line is left out unless it reads itself, as in `x = x + 1`).
    private(set) var uses: [String: [Int]] = [:]
    /// Line → the variables it reads, in order, lowercased.
    private(set) var readsByLine: [Int: [String]] = [:]

    init(text: String, functionLibrary: String = "") {
        var scope = SyntaxScope(functionLibrary: functionLibrary)
        for (index, line) in text.components(separatedBy: .newlines).enumerated() {
            let spans = SyntaxHighlighter.spans(in: line, scope: &scope)
            // Only what the highlighter also treats as a variable (it skips `#` headings and functions `f(x) = …`).
            let defined = Self.assignedName(in: line).flatMap { scope.variables.contains($0.lowercased()) ? $0 : nil }
            if let defined { definitions.append(Definition(name: defined, line: index)) }

            var skippedOwnName = false
            for span in spans where span.role == .variable {
                let name = (line as NSString).substring(with: span.range).lowercased()
                // The assigned name on the left of `=` is a definition, not a use.
                if name == defined?.lowercased(), skippedOwnName == false { skippedOwnName = true; continue }
                readsByLine[index, default: []].append(name)
                if uses[name]?.last != index { uses[name, default: []].append(index) }
            }
        }
    }

    /// The assignment in force at `line`: the last one at or above it, else the first below (a use before any definition).
    func definition(of name: String, at line: Int) -> Definition? {
        let matching = definitions.filter { $0.name.lowercased() == name.lowercased() }
        return matching.last { $0.line <= line } ?? matching.first
    }

    /// What the inspector shows for the caret's line: the variable it defines, else the first one it reads.
    func focusedName(onLine line: Int) -> String? {
        definitions.first { $0.line == line }?.name ?? readsByLine[line]?.first.flatMap { name in definition(of: name, at: line)?.name ?? name }
    }

    /// Every variable once, in the order it was first defined, each with its last definition.
    var latestDefinitions: [Definition] {
        var seen: [String: Int] = [:]
        var result: [Definition] = []
        for definition in definitions {
            let key = definition.name.lowercased()
            if let index = seen[key] { result[index] = definition } else { seen[key] = result.count; result.append(definition) }
        }
        return result
    }

    /// `sum`, `total`, `subtotal`, `avg`/`average` and `sum in …`, alone or assigned (`total = sum`), after any label.
    static func isAggregate(_ line: String) -> Bool {
        var body = SyntaxHighlighter.body(of: line).trimmingCharacters(in: .whitespaces).lowercased()
        if let name = assignedName(in: body) {
            body = body.dropFirst(name.count).drop { $0.isWhitespace }.dropFirst().trimmingCharacters(in: .whitespaces)
        }
        return ["sum", "total", "subtotal", "avg", "average"].contains(body) || body.hasPrefix("sum in ")
    }

    /// The line a note is summed up by in the sidebar: its last total (`sum`, `total`, …), else its last result.
    static func headline(of lines: [CalculationLine]) -> CalculationLine? {
        let results = lines.filter { $0.result != nil }
        return results.last { isAggregate($0.source) } ?? results.last
    }

    /// `name` in `name = …` (letters, digits and `_`, starting with a letter or `_`), not `==`.
    static func assignedName(in line: String) -> String? {
        let body = SyntaxHighlighter.body(of: line).drop { $0.isWhitespace }
        guard let first = body.first, first.isASCII, first.isLetter || first == "_" else { return nil }
        let name = body.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
        let rest = body.dropFirst(name.count).drop { $0.isWhitespace }
        guard rest.first == "=", rest.dropFirst().first != "=" else { return nil }
        return String(name)
    }
}
