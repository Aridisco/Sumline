import Foundation
import Testing
@testable import Sumline

struct NoteVariablesTests {
    private let note = """
    # Hours
    Rate = 65 EUR
    design = 22
    build = 31 * rate
    net = design * rate + build
    rate = 70 EUR
    later = rate * 2
    """

    @Test("Definitions keep their typed name and line; uses leave out the defining line")
    func definitionsAndUses() {
        let variables = NoteVariables(text: note)
        #expect(variables.definitions.map(\.name) == ["Rate", "design", "build", "net", "rate", "later"])
        #expect(variables.definitions.first?.line == 1)
        #expect(variables.uses["rate"] == [3, 4, 6])
        #expect(variables.uses["design"] == [4])
        #expect(variables.uses["net"] == nil)
    }

    @Test("The inspector follows the caret: the line's own variable, else the first it reads")
    func focus() {
        let variables = NoteVariables(text: note)
        #expect(variables.focusedName(onLine: 2) == "design")
        #expect(variables.focusedName(onLine: 0) == nil)
        // Line 3 defines `build`, so that wins over the `rate` it reads.
        #expect(variables.focusedName(onLine: 3) == "build")
        // A reassignment changes which definition is in force.
        #expect(variables.definition(of: "rate", at: 4)?.line == 1)
        #expect(variables.definition(of: "rate", at: 6)?.line == 5)
        #expect(variables.latestDefinitions.map(\.line) == [5, 2, 3, 4, 6])
    }

    @Test("A variable that reads itself counts as a use", arguments: ["x = 1\nx = x + 1"])
    func selfReference(text: String) {
        #expect(NoteVariables(text: text).uses["x"] == [1])
    }

    @Test("Totals are told apart from ordinary lines", arguments: [
        ("sum", true), ("Total", true), ("  subtotal  ", true), ("avg", true), ("average", true),
        ("total = sum", true), ("sum in USD", true), ("Groceries: sum", true),
        ("total = 5 + 3", false), ("summary = 4", false), ("5 + 3 // sum", false), ("x == 1", false),
    ])
    func aggregates(line: String, expected: Bool) {
        #expect(NoteVariables.isAggregate(line) == expected)
    }
}

struct TemplateReceiptTests {
    @Test("A note's headline is its last total, else its last result")
    func headline() {
        let engine = CalculatorEngine()
        #expect(NoteVariables.headline(of: engine.evaluate(document: "5\n7\nsum\n2 * 3"))?.id == 2)
        #expect(NoteVariables.headline(of: engine.evaluate(document: "5\n7\n\n// done"))?.id == 1)
        #expect(NoteVariables.headline(of: engine.evaluate(document: "// nothing")) == nil)
    }

    @Test("Labels come from `Label: value`, not from times or plain lines", arguments: [
        ("Tip amount: Bill * Tip", "Tip amount"), ("2:30 + 1 h", nil), ("x = 4", nil), ("Done:", "Done"),
    ])
    func label(line: String, expected: String?) {
        #expect(SyntaxHighlighter.label(of: line) == expected)
    }

    @Test("A receipt shows calculations that refer to template fields directly")
    func computedAssignmentsWithFields() throws {
        let template = """
        # Shopping total
        Apples = {{Apples}} EUR
        Bread = €{{Bread}}
        Total = {{Apples}} + {{Bread}} EUR
        """
        let text = try #require(TemplateFiller.fill(template, with: ["Apples": "3", "Bread": "2"]))
        let rows = TemplateReceipt.rows(template: template, lines: CalculatorEngine().evaluate(document: text), precision: 2)
        #expect(rows.map(\.label) == ["Total"])
        #expect(rows.last?.kind == .total)
        #expect(rows.last?.value == "5 EUR")
    }

    @Test("The travel receipt keeps its costs that multiply a field by a quantity")
    func travelReceipt() throws {
        let template = try #require(TemplateStore.builtIns(in: .main).first { $0.id == "trip-budget" })
        let text = try #require(TemplateFiller.fill(template.text, with: template.example ?? [:]))
        let rows = TemplateReceipt.rows(template: template.text, lines: CalculatorEngine().evaluate(document: text), precision: 2)
        #expect(rows.first { $0.label == "Flights" }?.value == "360 EUR")
        #expect(rows.first { $0.label == "Stay" }?.value == "570 EUR")
        #expect(!rows.contains { $0.label == "Travelers" || $0.label == "Buffer" })
    }

    @Test("The tip template's receipt lists the computed lines, not its inputs, and ends on the total")
    func tipReceipt() throws {
        let template = try #require(TemplateStore.builtIns(in: .main).first { $0.id == "tip-split" })
        let text = try #require(TemplateFiller.fill(template.text, with: ["Bill": "84 EUR", "Tip %": "15", "People": "3"]))
        let rows = TemplateReceipt.rows(template: template.text, lines: CalculatorEngine().evaluate(document: text), precision: 2)
        #expect(rows.map(\.label) == ["Tip amount", "With tip", "Each pays"])
        #expect(rows.last?.kind == .total)
        #expect(rows.allSatisfy { $0.value != nil })
    }
}
