import Foundation

nonisolated enum SyntaxRole: Sendable {
    case number, unit, variable, function, label, comment
    /// `+ - * / = ( )` and the words that join values (`of`, `in`, `to`…): quieter than the values themselves.
    case `operator`
}

/// Names a note has defined so far, read top to bottom like the engine does.
nonisolated struct SyntaxScope: Sendable, Equatable {
    var variables: Set<String> = []
    var functions: Set<String> = []

    /// A scope that already holds the functions of the Settings library.
    init(functionLibrary: String = "") {
        functions = Set(UserFunction.library(from: functionLibrary).keys)
    }

    /// Adds what `line` defines (`x = …`, `f(x) = …`), without coloring it: the cheap way to know the scope above a line.
    mutating func define(from line: String) {
        guard line.contains("="), line.trimmingCharacters(in: .whitespaces).hasPrefix("#") == false else { return }
        let parts = SyntaxHighlighter.split(Array(line))
        define(body: String(parts.code[parts.bodyStart...]))
    }

    fileprivate mutating func define(body: String) {
        // Read by hand: this runs for every line above an edit, and a regex per line is what made it slow.
        let characters = body.drop { $0.isWhitespace }
        guard let first = characters.first, first.isASCII, first.isLetter || first == "_" else { return }
        let name = characters.prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
        let rest = characters.dropFirst(name.count).drop { $0.isWhitespace }
        if rest.first == "=" {
            variables.insert(name.lowercased())
        } else if rest.first == "(", UserFunction.definition(in: body.trimmingCharacters(in: .whitespaces)) != nil {
            functions.insert(name.lowercased())
        }
    }
}

/// Which parts of a line the editor colors. Reuses `Tokenizer`, so the colors can't disagree with what the engine reads.
nonisolated enum SyntaxHighlighter {
    /// What the engine ignores (`"quoted text"`, a trailing `//` comment, a `Label:`) found in `characters`:
    /// `code` is the line with comments cut and quotes blanked (so offsets still line up), `bodyStart` where the label ends.
    fileprivate static func split(_ characters: [Character]) -> (code: [Character], spans: [(role: SyntaxRole, range: Range<Int>)], bodyStart: Int) {
        var spans: [(role: SyntaxRole, range: Range<Int>)] = []
        var code = characters
        var index = 0
        var commentStart: Int?
        while index < characters.count {
            if characters[index] == "\"", let close = characters[(index + 1)...].firstIndex(of: "\"") {
                spans.append((.comment, index..<close + 1))
                for blank in index...close { code[blank] = " " }
                index = close + 1
            } else if characters[index] == "/", index + 1 < characters.count, characters[index + 1] == "/" {
                commentStart = index
                break
            } else {
                index += 1
            }
        }
        if let commentStart {
            spans.append((.comment, commentStart..<characters.count))
            code.removeSubrange(commentStart...)
        }

        // "Label: value" needs a space after the colon (so 2:30 isn't a label), or the colon ends the line.
        var bodyStart = 0
        let trimmedEnd = code.lastIndex { $0.isWhitespace == false }.map { $0 + 1 } ?? 0
        let colon = (0..<max(0, code.count - 1)).first { code[$0] == ":" && code[$0 + 1] == " " }
            ?? (trimmedEnd > 0 && code[trimmedEnd - 1] == ":" ? trimmedEnd - 1 : nil)
        if let colon {
            spans.append((.label, 0..<colon + 1))
            bodyStart = colon + 1
        }
        return (code, spans, bodyStart)
    }

    private static let joiningWords: Set<String> = ["of", "in", "to", "as", "per", "off", "on"]

    /// The text before `:` in `Label: value`, or nil when the line has no label.
    static func label(of line: String) -> String? {
        let characters = Array(line)
        guard let span = split(characters).spans.first(where: { $0.role == .label }) else { return nil }
        return String(characters[span.range]).dropLast().trimmingCharacters(in: .whitespaces)
    }

    /// The part of `line` the engine evaluates: after any `label:`, with comments blanked out.
    static func body(of line: String) -> String {
        let parts = split(Array(line))
        return String(parts.code[parts.bodyStart...])
    }

    /// Spans in UTF-16 offsets of `line`. `scope` grows with the line's own definitions, so call it line by line, in order.
    static func spans(in line: String, scope: inout SyntaxScope) -> [(role: SyntaxRole, range: NSRange)] {
        let characters = Array(line)
        guard line.trimmingCharacters(in: .whitespaces).hasPrefix("#") == false else { return [] }
        let (code, labelAndComments, bodyStart) = split(characters)
        var spans = labelAndComments
        let body = String(code[bodyStart...])
        scope.define(body: body)

        for (token, range) in Tokenizer.tokenizeWithRanges(body) {
            let role: SyntaxRole? = switch token {
            case .number: .number
            case .currency: .unit
            case .plus, .minus, .multiply, .divide, .modulo, .power, .percent, .leftParenthesis, .rightParenthesis: .operator
            case .invalid("="): .operator
            case let .identifier(name):
                if scope.variables.contains(name.lowercased()) { .variable }
                else if scope.functions.contains(name.lowercased()) || MathFunction(name: name) != nil { .function }
                else if UnitIdentifier.parse(name) != nil { .unit }
                else if Self.joiningWords.contains(name.lowercased()) { .operator }
                else { nil }
            default: nil
            }
            if let role { spans.append((role, range.lowerBound + bodyStart..<range.upperBound + bodyStart)) }
        }

        // Character offsets → UTF-16 offsets of the original line.
        var offsets = [0]
        offsets.reserveCapacity(characters.count + 1)
        for character in characters { offsets.append(offsets.last! + character.utf16.count) }
        return spans.map { ($0.role, NSRange(location: offsets[$0.range.lowerBound], length: offsets[$0.range.upperBound] - offsets[$0.range.lowerBound])) }
    }
}
