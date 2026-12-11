import AppKit
import Foundation
import Testing
@testable import Sumline

struct EditorTests {
    private let engine = CalculatorEngine()

    @Test("Empty notes rotate valid calculations and keep the prompt stable while editing")
    func emptyNoteExamplesRotate() {
        let expected = ["5 km in miles", "20% of 340 EUR", "rate = 65 €/h", "today + 3 weeks"]
        var rotation = EmptyNoteExamples()
        rotation.update(for: nil, isEmpty: true)
        #expect(rotation.prompt == nil)
        for example in expected + expected.prefix(1) {
            let noteID = UUID()
            rotation.update(for: noteID, isEmpty: false)
            #expect(rotation.prompt == nil)
            rotation.update(for: noteID, isEmpty: true)
            let prompt = "Type a calculation, like \(example)"
            #expect(rotation.prompt == prompt)
            #expect(engine.evaluate(document: example).first?.result != nil, Comment(rawValue: example))
            rotation.update(for: noteID, isEmpty: false)
            rotation.update(for: noteID, isEmpty: true)
            #expect(rotation.prompt == prompt)
        }
    }

    @MainActor
    @Test("A blank editor exposes the prompt as help and hides it on the first edit")
    func emptyNotePromptIsAccessibilityHelp() {
        let view = PredictiveTextView()
        let prompt = "Type a calculation, like 5 km in miles"
        view.emptyNotePrompt = prompt
        #expect(view.accessibilityHelp() == prompt)
        #expect(view.string.isEmpty)

        view.insertText("5", replacementRange: NSRange(location: 0, length: 0))
        #expect(view.string == "5")
        #expect(view.accessibilityHelp() == nil)

        view.setContent("")
        #expect(view.accessibilityHelp() == prompt)
        #expect(view.string.isEmpty)
    }

    // MARK: Notation

    private func format(_ source: String, _ notation: NumberNotation, precision: Int = 4) -> String? {
        engine.evaluate(document: source)[0].formattedResult(precision: precision, notation: notation)
    }

    @Test("Scientific and engineering notation", arguments: [
        ("5300", NumberNotation.scientific, "5.3 × 10³"),
        ("12345", .scientific, "1.2345 × 10⁴"),
        ("12345", .engineering, "12.345 × 10³"),
        ("5300", .engineering, "5.3 × 10³"),
        ("0.000125", .engineering, "125 × 10⁻⁶"),
        ("-0.000125", .scientific, "-1.25 × 10⁻⁴"),
        ("5", .scientific, "5 × 10⁰"),
        ("0", .engineering, "0"),
        ("1200000 m", .engineering, "1.2 × 10⁶ m")
    ] as [(String, NumberNotation, String)])
    func exponentialNotation(_ source: String, _ notation: NumberNotation, _ expected: String) {
        // Compared through the same number style, so a comma-decimal system locale still passes.
        let parts = expected.components(separatedBy: " × 10")
        let mantissa = Double(parts[0])!.formatted(.number.precision(.fractionLength(0...4)))
        let exponent = parts.count > 1 ? " × 10" + parts[1] : ""
        #expect(format(source, notation) == mantissa + exponent)
    }

    @Test("Rounding up to the next exponent carries")
    func notationCarries() {
        #expect(format("999999.99", .engineering, precision: 2) == "1 × 10⁶")
        #expect(format("99999.99999", .scientific) == "1 × 10⁵")
    }

    @Test("Standard notation, bases and percentages are untouched")
    func notationLeavesOtherFormats() {
        #expect(format("5300", .standard) == 5300.formatted(.number.precision(.fractionLength(0...4))))
        #expect(format("255 in hex", .scientific) == "0xFF")
        #expect(format("50%", .engineering) == "50%")
    }

    // MARK: Highlighting

    /// Operators are left out unless asked for: most tests are about values, names and comments.
    private func highlighted(_ lines: [String], operators: Bool = false) -> [[String]] {
        var scope = SyntaxScope()
        return lines.map { line in
            SyntaxHighlighter.spans(in: line, scope: &scope).filter { operators || $0.role != .operator }.map { span in
                let role = switch span.role {
                case .number: "number"
                case .unit: "unit"
                case .variable: "variable"
                case .function: "function"
                case .label: "label"
                case .comment: "comment"
                case .operator: "operator"
                }
                return "\(role):" + (line as NSString).substring(with: span.range)
            }
        }
    }

    @Test("Operators and joining words are quieter than the values")
    func highlightsOperators() {
        let roles = highlighted(["net = 5", "vat = 22% of (net + 1)"], operators: true)[1]
        #expect(roles == ["variable:vat", "operator:=", "number:22", "operator:%", "operator:of", "operator:(",
                          "variable:net", "operator:+", "number:1", "operator:)"])
    }

    @Test("Colors a label, numbers, units and a comment")
    func highlightsTokens() {
        #expect(highlighted(["Rent: 850 EUR // March"]) == [["comment:// March", "label:Rent:", "number:850", "unit:EUR"]])
    }

    @Test("Variables count once defined, functions and quoted text are recognised")
    func highlightsNamesInOrder() {
        let result = highlighted(["total = hotel", "hotel = 120 EUR", "sqrt(16) + total", "\"note 5\" 10", "f(x) = x * 2", "f(3)", "# Heading 5", "2:30 pm"])
        #expect(result[0] == ["variable:total"], "hotel isn't defined yet")
        #expect(result[1] == ["variable:hotel", "number:120", "unit:EUR"])
        #expect(result[2] == ["function:sqrt", "number:16", "variable:total"])
        #expect(result[3] == ["comment:\"note 5\"", "number:10"])
        #expect(result[4] == ["function:f", "number:2"], "the definition names the function; x is only a parameter")
        #expect(result[5] == ["function:f", "number:3"])
        #expect(result[6].isEmpty)
        #expect(result[7].first?.hasPrefix("number:2") == true, "a clock time isn't a label")
    }

    @Test("Ranges are UTF-16 offsets, so an emoji before a number doesn't shift it")
    func highlightsAfterEmoji() {
        #expect(highlighted(["🍕 5 kg"]) == [["number:5", "unit:kg"]])
    }

    @Test("A long note is colored fast")
    func highlightingLongNote() {
        let lines = (0..<5000).map { $0 % 3 == 0 ? "item\($0) = \($0) EUR" : "Cost: item\($0 - $0 % 3) * 2 + sqrt(16) // note" }
        let clock = ContinuousClock()
        var scope = SyntaxScope()
        let elapsed = clock.measure { for line in lines { _ = SyntaxHighlighter.spans(in: line, scope: &scope) } }
        print("highlight 5000 lines:", elapsed)
        #expect(elapsed < .seconds(1))
    }

    // MARK: Completion candidates

    @Test("Candidates: variables, then units in the note, then functions", arguments: [
        (["hotel = 1", "height = 2", "ho", "h"], 2, ["hotel"]),
        (["hotel = 1", "hotpot = 2", "hot"], 2, ["hotel", "hotpot"]),
        (["root = 3", "ro"], 1, ["root", "round"]),
        (["3 kilometers", "2 kilo"], 1, ["kilometers"]),
        (["si"], 0, ["sin", "sinh"]),
        (["sin"], 0, ["sinh"]),
        (["x"], 0, []),
        (["total = 5", "2 * to"], 1, ["total"]),
        (["2 + par", "parking = 6"], 0, []),
        (["vat(x) = x * 1.22", "va"], 1, ["vat"]),
        (["va"], 0, []),
        (["va", "vat(x) = x * 1.22"], 0, []),
        (["# Costs", "Net: vat(x) = x", "vat2 = 1", "va"], 3, ["vat2", "vat"])
    ] as [([String], Int, [String])])
    func candidates(_ sources: [String], _ index: Int, _ expected: [String]) {
        #expect(SumlinePredictionRules.completionCandidates(for: sources[index], in: sources, at: index, functionLibrary: "") == expected)
    }

    @Test("Functions from the Settings library are offered, after the note's own, before the built-in ones")
    func candidatesIncludeLibrary() {
        let sources = ["tip(x) = x * 0.1", "t"]
        #expect(SumlinePredictionRules.completionCandidates(for: "ti", in: ["ti"], at: 0, functionLibrary: "tip(x) = x * 0.1\nnot a definition\ntier(a, b) = a") == ["tip", "tier"])
        #expect(SumlinePredictionRules.completionCandidates(for: "ta", in: ["tip(x) = 1", "ta"], at: 1, functionLibrary: "tax(x) = x") == ["tax", "tan", "tanh"])
        #expect(sources.count == 2)
    }

    @Test("Defining without coloring finds the same names the highlighter does")
    func defineMatchesHighlighting() {
        let lines = ["# x = 1", "Rent: hotel = 5 // y = 2", "\"z = 3\"", "f(a) = a * 2", "Total = hotel + f(1)"]
        var viaSpans = SyntaxScope(), viaDefine = SyntaxScope()
        for line in lines {
            _ = SyntaxHighlighter.spans(in: line, scope: &viaSpans)
            viaDefine.define(from: line)
        }
        #expect(viaDefine == viaSpans)
        #expect(viaDefine.variables == ["hotel", "total"])
        #expect(viaDefine.functions == ["f"])
    }

    @Test("Finding what is defined above an edit is cheap even in a long note")
    func scopeAboveAnEditIsCheap() {
        let lines = (0..<5000).map { $0 % 3 == 0 ? "item\($0) = \($0) EUR" : "Cost: item\($0 - $0 % 3) * 2 + sqrt(16) // note" }
        var scope = SyntaxScope()
        let elapsed = ContinuousClock().measure { for line in lines { scope.define(from: line) } }
        print("define 5000 lines:", elapsed)
        #expect(scope.variables.count == 1667)
        #expect(elapsed < .milliseconds(500))
    }

    @MainActor
    @Test("The title reserves caption space once, after all wrapped lines")
    func wrappedTitleReservesCaptionSpaceAfterParagraph() throws {
        let view = PredictiveTextView()
        view.baseFontSize = 15
        view.setContent("# A heading long enough to wrap across several lines in a narrow editor\n2 + 2")

        let paragraph = try #require(view.textStorage?.attribute(.paragraphStyle, at: 2, effectiveRange: nil) as? NSParagraphStyle)
        #expect(paragraph.lineSpacing < SumlineAppearance.editorLineSpacing(for: 15))
        #expect(paragraph.paragraphSpacing + paragraph.lineSpacing == SumlineAppearance.titleSpacing(for: 15))
    }

    // MARK: Incremental coloring

    private let longNote = "hotel = 2\nCost: hotel * 3 EUR // c\nf(x) = x\nf(2)\nrate = 5\nrate + 1\n# Heading\nhotels + 1"

    private func colors(of view: PredictiveTextView) -> [NSColor?] {
        (0..<(view.string as NSString).length).map { view.textStorage?.attribute(.foregroundColor, at: $0, effectiveRange: nil) as? NSColor }
    }

    /// Edits like the coordinator does (old definitions, replace, restyle only what's dirty) and compares with a full pass.
    @MainActor
    private func expectIncrementalMatchesFull(replacing range: NSRange, with replacement: String, in note: String) {
        let view = PredictiveTextView()
        view.setContent(note)
        let old = view.string as NSString
        let before = GhostTextEditor.definitions(in: old.paragraphRange(for: range), of: old)
        view.textStorage?.replaceCharacters(in: range, with: replacement)
        let text = view.string as NSString
        let dirty = NSRange(location: range.location, length: (replacement as NSString).length)
        let after = GhostTextEditor.definitions(in: text.paragraphRange(for: dirty), of: text)
        view.styleHeadings(dirty: dirty, definitionsChanged: after != before)

        let fresh = PredictiveTextView()
        fresh.setContent(view.string)
        let a = colors(of: view), b = colors(of: fresh)
        if let i = zip(a, b).enumerated().first(where: { $0.element.0 != $0.element.1 })?.offset {
            print("DIFF at", i, "of", a.count, a[i] as Any, b[i] as Any, "text:", (text.substring(from: max(0, i - 3)) as String).prefix(12))
        }
        #expect(a == b, "edit \(range) → \(replacement.debugDescription)")
    }

    @MainActor
    @Test("Restyling only the edited lines gives the colors a full pass would", arguments: [
        (NSRange(location: 5, length: 0), "s"),   // hotel → hotels: a new name, later lines change
        (NSRange(location: 0, length: 5), "x"),   // hotel → x: a name disappears
        (NSRange(location: 30, length: 1), "4"),  // 3 → 4: no definitions change
        (NSRange(location: 10, length: 0), "\n"), // a new line in the middle
        (NSRange(location: 8, length: 2), ""),    // deletes across a line break
        (NSRange(location: 0, length: 0), "# "),  // a line becomes a heading
        (NSRange(location: 26, length: 0), " "),   // into the comment
        (NSRange(location: 78, length: 0), "\ny = 1")
    ] as [(NSRange, String)])
    func incrementalMatchesFull(_ range: NSRange, _ replacement: String) {
        expectIncrementalMatchesFull(replacing: range, with: replacement, in: longNote)
    }
}
