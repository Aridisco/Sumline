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
