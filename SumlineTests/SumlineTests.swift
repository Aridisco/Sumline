import AppKit
import CoreSpotlight
import Foundation
import os
import PDFKit
import Testing
@testable import Sumline

struct SumlineTests {
    private let engine = CalculatorEngine()

    @Test("Evaluates arithmetic and variable dependencies")
    func evaluatesVariables() {
        let lines = engine.evaluate(document: "Price = 8\nAmount = 3\nPrice * Amount")
        #expect(lines[0].result == CalculationValue(amount: 8, unit: nil))
        #expect(lines[1].result == CalculationValue(amount: 3, unit: nil))
        #expect(lines[2].result == CalculationValue(amount: 24, unit: nil))
    }

    @Test("Deeply nested parentheses return an error instead of crashing")
    func guardsNestingDepth() {
        let deep = String(repeating: "(", count: 10_000) + "1" + String(repeating: ")", count: 10_000)
        #expect(engine.evaluate(document: deep)[0].message == CalculatorError.tooDeeplyNested.localizedDescription)
        #expect(engine.evaluate(document: String(repeating: "-", count: 10_000) + "1")[0].message == CalculatorError.tooDeeplyNested.localizedDescription)
        #expect(engine.evaluate(document: "((((2 + 3)) * 4))")[0].result == CalculationValue(amount: 20, unit: nil))
    }

    @Test("Converts compatible length units")
    func convertsLength() {
        let line = engine.evaluate(document: "4 cm in inches")[0]
        let result = line.result
        #expect(result?.unit == .inch)
        #expect(abs((result?.amount ?? 0) - 1.5748) < 0.001)
    }

    @Test("Applies percentage-off expressions")
    func calculatesPercentageOff() {
        let line = engine.evaluate(document: "10% off $99.99")[0]
        #expect(line.result?.unit == .usd)
        #expect(abs((line.result?.amount ?? 0) - 89.991) < 0.001)
    }

    @Test("Sums calculations until an empty line")
    func sumsBlock() {
        let lines = engine.evaluate(document: "10 EUR\n15 EUR\nsum")
        #expect(lines[2].result == CalculationValue(amount: 25, unit: .eur))
    }

    @Test("Converts a sum then applies a percentage")
    func convertsAndDiscountsSum() {
        let lines = engine.evaluate(document: "$10\n4 GBP in EUR\nsum in USD - 4%")
        #expect(lines[2].result?.unit == .usd)
        #expect(abs((lines[2].result?.amount ?? 0) - 14.4768) < 0.001)
    }

    @Test("Formats relative dates as dates rather than timestamps")
    func calculatesRelativeDate() {
        let now = Date(timeIntervalSince1970: 0)
        let line = engine.evaluate(document: "today + 2 weeks", now: now)[0]
        #expect(line.result?.date != nil)
        #expect(line.displayResult?.contains("1970") == true)
    }

    @Test("Solves a value from its percentage")
    func calculatesValueFromPercentage() {
        let line = engine.evaluate(document: "20% of what is 30 cm")[0]
        #expect(line.result == CalculationValue(amount: 150, unit: .centimeter))
    }

    @Test("Understands next Friday plus whole weeks")
    func calculatesNextFriday() {
        let monday = Date(timeIntervalSince1970: 345_600)
        let line = engine.evaluate(document: "next friday + 2 weeks", now: monday)[0]
        #expect(line.result?.date != nil)
    }

    @Test("Rejects overflowing next-Friday offsets without trapping")
    func rejectsOverflowingNextFridayOffset() {
        let line = engine.evaluate(document: "next friday + \(Int.max) weeks")[0]
        #expect(line.result == nil)
        #expect(line.message == CalculatorError.invalidExpression.localizedDescription)
    }

    @Test("Reports an unknown variable instead of crashing")
    func reportsUnknownVariable() {
        let line = engine.evaluate(document: "missingValue + 1")[0]
        #expect(line.result == nil)
        #expect(line.message?.contains("Unknown variable") == true)
    }

    @Test("Explanations expose only dependencies and values verified by the engine")
    func explanationFactsComeFromEngine() throws {
        let lines = engine.evaluate(document: "Price = 8 EUR\nAmount = 3\nTotal = Price * Amount")
        let target = try #require(lines.last)

        let steps = engine.explanationSteps(for: target, in: lines)

        #expect(steps == [
            "Uses Price = 8 EUR",
            "Uses Amount = 3",
            "Result: 24 EUR"
        ])
    }

    @Test("Error explanations expose the deterministic diagnostic")
    func errorExplanationUsesEngineDiagnostic() throws {
        let line = try #require(engine.evaluate(document: "Missing + 1").first)
        #expect(engine.explanationSteps(for: line, in: [line]) == [
            "Error: Unknown variable: Missing"
        ])
    }

    @Test("Rejects unsupported symbols instead of truncating the expression", arguments: [
        "2 @ 3", "8 = 8", "4 ! 2", "1 ~ 1"
    ])
    func rejectsUnsupportedSymbols(_ source: String) {
        let line = engine.evaluate(document: source)[0]
        #expect(line.result == nil)
        #expect(line.message == CalculatorError.invalidExpression.localizedDescription)
    }

    @Test("Rejects malformed numbers instead of returning NaN", arguments: [
        "1.2.3 + 4", "1,2,3", ". + 1", "2.,3"
    ])
    func rejectsMalformedNumbers(_ source: String) {
        let line = engine.evaluate(document: source)[0]
        #expect(line.result == nil)
        #expect(line.message == CalculatorError.invalidExpression.localizedDescription)
    }

    @Test("Reports division by zero without producing infinity", arguments: [
        "1 / 0", "10 / (3 - 3)", "0% of what is 30", "10 mod 0"
    ])
    func reportsDivisionByZero(_ source: String) {
        let line = engine.evaluate(document: source)[0]
        #expect(line.result == nil)
        #expect(line.message == CalculatorError.divisionByZero.localizedDescription)
    }

    @Test("Rejects non-finite arithmetic results")
    func rejectsNonFiniteResults() {
        let line = engine.evaluate(document: "10 ^ 10000")[0]
        #expect(line.result == nil)
        #expect(line.message == CalculatorError.nonFiniteResult.localizedDescription)
    }

    @Test("Rejects malformed or overflowing aggregate percentages", arguments: [
        "10 USD\n20 USD\nsum in EUR - nope",
        "10 USD\n20 USD\nsum in EUR - 5% - 2%"
    ])
    func rejectsUnsafePercentages(_ source: String) throws {
        let line = try #require(engine.evaluate(document: source).last)
        #expect(line.result == nil)
        #expect(line.message != nil)
    }

    @Test("Rejects percentage arithmetic that overflows")
    func rejectsOverflowingPercentage() throws {
        let huge = String(repeating: "9", count: 308)
        let line = try #require(engine.evaluate(document: "\(huge)% on \(huge)").last)
        #expect(line.result == nil)
        #expect(line.message == CalculatorError.nonFiniteResult.localizedDescription)
    }

    @Test("Rejects fractional relative dates rather than silently rounding")
    func rejectsFractionalRelativeDate() {
        let line = engine.evaluate(document: "today + 2.5 weeks")[0]
        #expect(line.result == nil)
        #expect(line.message == CalculatorError.invalidExpression.localizedDescription)
    }

    @Test("PRD acceptance prototype: variables, cascade, currency, explicit percentage, weight and date")
    func prdAcceptancePrototype() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let document = """
        # Weekend trip

        People = 2
        Hotel = 140 EUR
        Meals = 35 EUR per person
        Transport = 48 EUR
        Subtotal = Hotel + Meals * People + Transport
        Discount = 10%
        Total = Subtotal - Discount

        1.5 kg in pounds
        today + 2 weeks
        """
        let lines = engine.evaluate(document: document, now: now)
        #expect(lines[6].result == CalculationValue(amount: 258, unit: .eur))
        #expect(lines[7].displayResult == "10%")
        let total = try #require(lines[8].result)
        #expect(total.unit == .eur)
        #expect(abs(total.amount - 232.2) < 0.0001)
        let weight = try #require(lines[10].result)
        #expect(weight.unit == .pound)
        #expect(abs(weight.amount - 3.30693) < 0.0001)
        #expect(lines[11].result?.date == Calendar.current.date(byAdding: .day, value: 14, to: now))
    }

    @Test("Arithmetic follows precedence, separators, percentages and verbal operators", arguments: [
        ("-2^2", -4.0), ("2^3^2", 512), ("2^-1", 0.5), ("-(2)^2", -4),
        ("1,000 + 1", 1001), ("1,000,000.5", 1_000_000.5), ("3,5 * 2", 7),
        ("10 mod 3", 1), ("-7 mod 3", -1), ("7 multiplied by 3", 21), ("20 divide by 4", 5), ("10 subtract 4", 6),
        ("200 + 10%", 220), ("200 - 10%", 180), ("10% + 5%", 0.15)
    ])
    func arithmeticRules(_ source: String, _ expected: Double) throws {
        let result = try #require(engine.evaluate(document: source)[0].result)
        #expect(abs(result.amount - expected) < 0.0000001)
    }

    @Test("Constants, keywords and units cannot be reassigned", arguments: ["e = 5", "pi = 3", "m = 2", "today = 1", "mod = 1"])
    func rejectsReservedNames(_ source: String) {
        let line = engine.evaluate(document: source)[0]
        #expect(line.result == nil)
        #expect(line.message?.contains("reserved") == true)
    }

    @Test("Relative dates support today, tomorrow, yesterday and signed offsets", arguments: [
        ("today", Calendar.Component.day, 0), ("tomorrow", .day, 1), ("yesterday", .day, -1),
        ("today - 3 days", .day, -3), ("tomorrow + 1 week", .day, 8), ("today + 1 year", .year, 1)
    ])
    func relativeDates(_ source: String, _ component: Calendar.Component, _ value: Int) {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let line = engine.evaluate(document: source, now: now)[0]
        #expect(line.result?.date == Calendar.current.date(byAdding: component, value: value, to: now))
    }

    @Test("Dates are never summed or combined as raw timestamps", arguments: ["today\n5\nsum", "d = today\nd + 5"])
    func rejectsDateArithmetic(_ source: String) throws {
        let line = try #require(engine.evaluate(document: source).last)
        #expect(line.result == nil)
        #expect(line.message == CalculatorError.incompatibleUnits.localizedDescription)
    }

    @Test("Comments, functions, units and scales", arguments: [
        ("Rent = 850 EUR // March", 850.0, UnitIdentifier?.some(.eur)), ("\"Rent\" 850 EUR", 850, .eur),
        ("10\n// note\n20\nsum", 30, nil),
        ("sqrt(16)", 4, nil), ("sqrt 16 + 1", 5, nil), ("round(2.6 kg)", 3, .kilogram), ("sin(30 deg)", 0.5, nil),
        ("sin 30°", 0.5, nil), ("cos(pi)", -1, nil), ("fact(5)", 120, nil), ("log(1000)", 3, nil), ("ln(e)", 1, nil),
        ("asin(1) in deg", 90, .degree),
        ("100 °C in °F", 212, .fahrenheit), ("32 fahrenheit in celsius", 0, .celsius), ("0 celsius in kelvin", 273.15, .kelvin),
        ("1 ha in m2", 10_000, .squareMeter), ("2 GB in MB", 2_000, .megabyte), ("1 mile in km", 1.609344, .kilometer),
        ("2 weeks in days", 14, .day), ("1 year in days", 365, .day), ("90 s in min", 1.5, .minute),
        ("5k", 5_000, nil), ("2M", 2_000_000, nil), ("3 billion", 3e9, nil), ("1.5k EUR", 1_500, .eur), ("5 m in cm", 500, .centimeter)
    ])
    func unitsFunctionsAndScales(_ source: String, _ expected: Double, _ unit: UnitIdentifier?) throws {
        let result = try #require(engine.evaluate(document: source).last?.result)
        #expect(abs(result.amount - expected) < 0.000001)
        #expect(result.unit == unit)
    }

    @Test("Function domain and unit errors are reported, not computed", arguments: [
        ("sqrt(-1)", CalculatorError.nonFiniteResult), ("fact(2.5)", .nonFiniteResult), ("sqrt(4 kg)", .incompatibleUnits),
        ("5 kg in °C", .incompatibleUnits), ("log = 3", .reservedName("log"))
    ])
    func functionErrors(_ source: String, _ error: CalculatorError) {
        #expect(engine.evaluate(document: source)[0].message == error.localizedDescription)
    }

    @Test("ECB feed is parsed and drives currency conversion")
    func parsesECBFeed() throws {
        let xml = """
        <gesmes:Envelope><Cube><Cube time='2026-10-30'>
        <Cube currency='USD' rate='1.1000'/><Cube currency='JPY' rate='170.00'/><Cube currency='BAD' rate='x'/>
        </Cube></Cube></gesmes:Envelope>
        """
        let rates = try #require(CurrencyRates.parseECB(xml))
        #expect(rates.perEuro == ["usd": 1.1, "jpy": 170])
        #expect(rates.isStale == false)
        #expect(CurrencyRates.parseECB("<html>maintenance</html>") == nil)

        let date = try #require(rates.date)
        #expect(rates.marked(asOf: date.addingTimeInterval(86_400)).isStale == false)
        #expect(rates.marked(asOf: date.addingTimeInterval(5 * 86_400)).isStale)

        let engine = CalculatorEngine(rates: rates)
        let converted = try #require(engine.evaluate(document: "11 USD in JPY")[0].result)
        #expect(abs(converted.amount - 1_700) < 0.0001)
        #expect(converted.usedRates)
        #expect(engine.evaluate(document: "10 EUR + 5 EUR")[0].result?.usedRates == false)
        #expect(engine.evaluate(document: "x = 10 USD in EUR\nx * 2")[1].result?.usedRates == true)
        #expect(engine.evaluate(document: "1 GBP in EUR")[0].message == CalculatorError.missingRate("GBP").localizedDescription)
    }

    @Test("Manual ECB refresh bypasses freshness and preserves the cache on failure")
    @MainActor
    func manualECBRefresh() async {
        let directory = URL.temporaryDirectory.appending(path: "SumlineRatesTests-\(UUID())")
        defer { try? FileManager.default.removeItem(at: directory) }
        let requests = OSAllocatedUnfairLock(initialState: 0)
        let store = CurrencyRateStore(cacheURL: directory.appending(path: "rates.json"),
                                      cryptoCacheURL: directory.appending(path: "crypto.json")) { request in
            let count = requests.withLock { value in value += 1; return value }
            let xml = "<Cube time='2026-12-10'><Cube currency='USD' rate='1.25'/></Cube>"
            guard let url = request.url,
                  let response = HTTPURLResponse(url: url, statusCode: count == 2 ? 503 : 200,
                                                 httpVersion: nil, headerFields: nil) else {
                throw URLError(.badServerResponse)
            }
            return (Data(xml.utf8), response)
        }
        let now = Date()
        await store.refreshIfNeeded(now: now)
        await store.refreshIfNeeded(now: now.addingTimeInterval(60))
        #expect(requests.withLock { $0 } == 1)
        #expect(store.current.perEuro["usd"] == 1.25)
        await store.refreshECBNow(now: now.addingTimeInterval(60))
        #expect(requests.withLock { $0 } == 2)
        #expect(store.ecbUpdateFailed)
        #expect(store.current.perEuro["usd"] == 1.25)
        await store.refreshECBNow(now: now.addingTimeInterval(120))
        #expect(requests.withLock { $0 } == 3)
        #expect(!store.ecbUpdateFailed)
        #expect(!store.isUpdatingECB)
    }

    @Test("Error ranges locate the original token and fall back to the expression")
    func diagnosticRanges() throws {
        let text = "# 🧾 Costs\n fuel: cost = \"per trip\" tic * 2 // leave the note alone\ncharge = 20 / 0"
        let lines = engine.evaluate(document: text)
        let ranges = CalculationLine.documentErrorRanges(lines)
        #expect(ranges.count == 2)
        let source = text as NSString
        #expect(source.substring(with: try #require(ranges.first)) == "tic")
        #expect(source.substring(with: try #require(ranges.last)) == "20 / 0")

        let dependency = engine.evaluate(document: "fuel = 8 / 0\ntotal = fuel * 3")[1]
        #expect((dependency.source as NSString).substring(with: try #require(dependency.errorRange)) == "fuel")
    }

    @Test("Total search uses the sidebar headline and compatible units")
    func searchesNoteTotals() throws {
        let rates = CurrencyRates(perEuro: ["usd": 1.2], date: nil, source: "Test", isStale: false)
        let above = try #require(NoteTotalQuery("> 1,000 €", rates: rates))
        #expect(above.matches(document: "700 EUR\n500 EUR\nsum\n1 EUR"))
        #expect(!above.matches(document: "100 EUR\n200 EUR\nsum\n4,000 EUR"))
        #expect(above.matches(document: "1,440 USD"))
        #expect(!above.matches(document: "2,000 kg"))
        #expect(!above.matches(document: "2,000"))
        #expect(!above.matches(document: "# No total"))

        let below = try #require(NoteTotalQuery("< 50 kg", rates: rates))
        #expect(below.matches(document: "35,000 g"))
        #expect(!below.matches(document: "50,000 g"))
        #expect(NoteTotalQuery("trip", rates: rates) == nil)
    }

    @Test("A clock search uses the time displayed with a note's result")
    func searchesClockTotals() throws {
        let query = try #require(NoteTotalQuery("= 16:30", rates: .builtIn))
        #expect(query.matches(document: "16:30 UTC in UTC"))
        #expect(!query.matches(document: "16:31 UTC in UTC"))
        #expect(!query.matches(document: "today"))
        #expect(!query.matches(document: "16.5"))
    }

    @Test("The inspector launch setting can override its last state")
    func inspectorLaunchSetting() throws {
        let name = "SumlineInspectorTests-\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(SumlineSettings.inspectorStartsVisible(in: defaults))
        defaults.set(false, forKey: SumlineSettings.inspectorVisibleKey)
        #expect(SumlineSettings.inspectorStartsVisible(in: defaults))
        defaults.set("last", forKey: SumlineSettings.inspectorAtLaunchKey)
        #expect(!SumlineSettings.inspectorStartsVisible(in: defaults))
        defaults.set(true, forKey: SumlineSettings.inspectorVisibleKey)
        defaults.set("hidden", forKey: SumlineSettings.inspectorAtLaunchKey)
        #expect(!SumlineSettings.inspectorStartsVisible(in: defaults))
        defaults.set("last", forKey: SumlineSettings.inspectorAtLaunchKey)
        #expect(SumlineSettings.inspectorStartsVisible(in: defaults))
    }

    @Test("Copy all puts each result after its line, tab-separated")
    func clipboardTextIncludesResults() {
        let lines = engine.evaluate(document: "# Trip\nPeople = 2\nnote text\n\nPeople * 3")
        #expect(CalculationLine.clipboardText(for: lines) == "# Trip\nPeople = 2\t2\nnote text\n\nPeople * 3\t6")
    }

    @Test("Clock times convert between zones without breaking labels or unit conversions")
    func clockTimesAcrossZones() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000) // 2027-01-15 08:00 UTC
        let lines = engine.evaluate(document: "2:30 pm HKT in Berlin\nnow in Tokyo\n5 in cm\nFee: 4 GBP in EUR\n9:00 Atlantis in Rome", now: now)
        // 14:30 in Hong Kong (UTC+8) is 06:30 UTC.
        #expect(lines[0].result?.date == Date(timeIntervalSince1970: 1_799_994_600))
        #expect(lines[0].result?.timeZone?.identifier == "Europe/Berlin")
        #expect(lines[0].displayResult?.hasSuffix("Berlin") == true)
        #expect(lines[1].result?.date == now)
        #expect(lines[1].result?.timeZone?.identifier == "Asia/Tokyo")
        #expect(lines[2].result?.unit == .centimeter)
        #expect(lines[3].result?.unit == .eur)
        #expect(lines[4].message == CalculatorError.unknownTimeZone("atlantis").localizedDescription)
    }

    @Test("Lines of plain words are text, not errors")
    func plainTextLinesHaveNoDiagnostic() {
        let lines = engine.evaluate(document: "MOTO\nGroceries for the week\nmissing + 1\nprice times tax")
        #expect(lines[0].message == nil && lines[0].result == nil)
        #expect(lines[1].message == nil)
        #expect(lines[2].message != nil)
        // Operator words still mean a calculation was intended.
        #expect(lines[3].message == nil, "no symbols or digits: treated as text")
    }

    @Test("Local AI fallback keeps a request reviewable and non-destructive")
    func aiFallbackProducesReviewableDraft() {
        let proposal = SumlineAIService.fallbackProposal(request: "something ambiguous")
        #expect(proposal.source == .localFallback)
        #expect(proposal.lines.contains { $0.hasPrefix("//") })
    }

    @Test("AI proposal validation rejects source the deterministic engine cannot evaluate")
    func proposalValidationUsesCalculatorEngine() {
        let proposal = SumlineAIService.validate(.init(lines: ["3 + 4", "missingVariable + 1", "Buy milk"], rationale: "test", source: .onDevice))
        #expect(proposal.lines == ["3 + 4"])
    }

    @Test("AI proposal validation preserves valid variable dependencies")
    func proposalValidationUsesPriorGeneratedLines() {
        let proposal = SumlineAIService.validate(.init(
            lines: ["Price = 8", "Amount = 3", "Total = Price * Amount"],
            rationale: "test",
            source: .onDevice
        ))
        #expect(proposal.lines == ["Price = 8", "Amount = 3", "Total = Price * Amount"])
    }

    @Test("AI proposal validation can use existing document variables")
    func proposalValidationUsesDocumentContext() {
        let proposal = SumlineAIService.validate(
            .init(lines: ["Scenario = 12% on Price"], rationale: "test", source: .onDevice),
            against: "Price = 100 EUR"
        )
        #expect(proposal.lines == ["Scenario = 12% on Price"])
    }

    @Test("AI proposal validation rejects embedded newlines in structured items")
    func proposalValidationRejectsEmbeddedNewlines() {
        let proposal = SumlineAIService.validate(.init(
            lines: ["1 + 1\nmissing + 2", "3 + 4"],
            rationale: "test",
            source: .onDevice
        ))
        #expect(proposal.lines == ["3 + 4"])
    }

    @Test("Read-only calculation tool delegates to the deterministic engine")
    func calculationToolUsesEngine() async throws {
        let output = try await SumlineCalculationTool().call(arguments: .init(source: "5 * 6"))
        #expect(output == "30")
    }

    @Test("Document tool exposes only the requested local snapshot")
    func documentToolIsReadOnly() async throws {
        let source = "Price = 5\nPrice * 2"
        let snapshot = SumlineDocumentSnapshot(text: source, lines: engine.evaluate(document: source), noteTitle: "Test")
        let tool = SumlineDocumentTool(snapshot: snapshot)
        #expect(try await tool.call(arguments: .init(includeResults: false)) == source)
        let withResults = try await tool.call(arguments: .init(includeResults: true))
        #expect(withResults.contains("Price * 2 => 10"))
    }

    @Test("Inline prediction rejects multiline and repeated completions")
    func inlinePredictionValidation() {
        #expect(SumlinePredictionRules.isSafe(" EUR", after: "20 USD in"))
        #expect(SumlinePredictionRules.isSafe("\nEUR", after: "20 USD in") == false)
        #expect(SumlinePredictionRules.isSafe(" EUR", after: "20 USD in EUR") == false)
        #expect(SumlinePredictionRules.isDeterministicallyValid(" EUR", for: "20 USD in"))
        #expect(SumlinePredictionRules.isDeterministicallyValid(" + Missing", for: "20 USD") == false)
    }

    @Test("Note store persists edits, imports, and normalized metadata")
    @MainActor
    func noteStorePersistence() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }

        let store = NoteStore(fileURL: file)
        store.updateSelected(text: "# Budget\nRent = 850 EUR")
        store.appendToSelected("Utilities = 120 EUR")
        store.applyMetadata(.init(
            title: "  Monthly budget  ",
            summary: "  Recurring costs  ",
            tags: ["Budget", " budget ", "", "Home", "EUR", "Monthly", "Extra"]
        ))

        let savedID = try #require(store.selectedID)
        let reloaded = NoteStore(fileURL: file)
        let note = try #require(reloaded.notes.first(where: { $0.id == savedID }))
        #expect(note.text == "# Budget\nRent = 850 EUR\nUtilities = 120 EUR")
        #expect(note.title == "Monthly budget")
        #expect(note.summary == "Recurring costs")
        #expect(note.tags == ["Budget", "Home", "EUR", "Monthly", "Extra"])

        reloaded.importText("# Imported\n5 * 6", named: "  ")
        #expect(reloaded.selectedNote?.title == "Imported")
        #expect(reloaded.selectedNote?.summary == "# Imported\n5 * 6")
    }

    @Test("The last opened note is restored from preferences")
    @MainActor
    func restoresLastOpenedNote() throws {
        let name = "SumlineLastNoteTests-\(UUID())"
        let file = URL.temporaryDirectory.appending(path: "\(name).json")
        let defaults = try #require(UserDefaults(suiteName: name))
        defer {
            defaults.removePersistentDomain(forName: name)
            try? FileManager.default.removeItem(at: file)
        }
        let store = NoteStore(fileURL: file, selectionDefaults: defaults)
        store.importText("10 EUR", named: "First")
        let first = try #require(store.selectedNote)
        store.importText("20 EUR", named: "Second")
        store.select(first)
        let reloaded = NoteStore(fileURL: file, selectionDefaults: defaults)
        #expect(reloaded.notes.first?.title == "Second")
        #expect(reloaded.selectedNote?.id == first.id)
    }

    @Test("Creating a scenario copies the note without modifying the original")
    @MainActor
    func scenarioIsNonDestructive() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = NoteStore(fileURL: file)
        store.updateSelected(text: "Price = 100 EUR")
        let originalID = try #require(store.selectedID)

        store.createScenario(lines: ["Scenario = 12% on Price"])

        let original = try #require(store.notes.first(where: { $0.id == originalID }))
        #expect(original.text == "Price = 100 EUR")
        #expect(store.selectedID != originalID)
        #expect(store.selectedNote?.text == "Price = 100 EUR\n\nScenario = 12% on Price")
        #expect(store.selectedNote?.tags.contains("scenario") == true)
    }

    @Test("Empty Markdown headings keep a usable note title")
    @MainActor
    func emptyHeadingKeepsFallbackTitle() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = NoteStore(fileURL: file)

        store.updateSelected(text: "#")

        #expect(store.selectedNote?.title == "Untitled Calculation")
    }

    @Test("Debounced typing is written on flush and survives a reload")
    @MainActor
    func noteStoreFlushesDebouncedEdits() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = NoteStore(fileURL: file)
        store.updateSelected(text: "Typed = 3")
        store.flush()
        let reloaded = NoteStore(fileURL: file)
        #expect(reloaded.notes.contains { $0.text == "Typed = 3" })
    }

    @Test("Rename survives edits, duplicate copies, delete can be restored")
    @MainActor
    func noteStoreRenameDuplicateDelete() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = NoteStore(fileURL: file)
        let id = try #require(store.selectedID)

        store.rename(id, to: "  Trip  ")
        store.updateSelected(text: "# Something else\n1 + 1")
        #expect(store.selectedNote?.title == "Trip")
        store.rename(id, to: "")
        #expect(store.selectedNote?.title == "Something else")

        store.duplicate(id)
        let copyID = try #require(store.selectedID)
        #expect(copyID != id)
        #expect(store.selectedNote?.text == "# Something else\n1 + 1")

        let removed = try #require(store.delete(copyID))
        #expect(store.notes.contains { $0.id == copyID } == false)
        store.restore(removed.note, at: removed.index)
        #expect(store.selectedID == copyID)
        #expect(store.notes.count == 2)
    }

    @Test("An unreadable notes file is moved aside, never overwritten")
    @MainActor
    func noteStoreKeepsUnreadableFile() throws {
        let directory = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appending(path: "notes.json")
        try Data("not json".utf8).write(to: file)

        let store = NoteStore(fileURL: file)
        #expect(store.saveError != nil)
        let backups = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.contains("unreadable") }
        #expect(backups.count == 1)
        let backup = try Data(contentsOf: directory.appending(path: backups[0]))
        #expect(String(decoding: backup, as: UTF8.self) == "not json")
    }

    @Test("The old notes array loads intact and folders and pins survive the first save")
    @MainActor
    func noteOrganizationMigratesLegacyArray() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let id = UUID()
        let legacy = Data("""
        [{"id":"\(id)","title":"Budget","text":"10 EUR","createdAt":0,"modifiedAt":0,"tags":["Travel"]}]
        """.utf8)
        try legacy.write(to: file)

        let store = NoteStore(fileURL: file)
        #expect(try Data(contentsOf: file) == legacy)
        #expect(store.selectedNote?.id == id)
        #expect(store.selectedNote?.pinned == false)
        #expect(store.selectedNote?.folderID == nil)
        store.saveFolder(named: " Trips ")
        store.saveFolder(named: "trips")
        #expect(store.folders.count == 1)
        let folder = try #require(store.folders.first)
        store.moveNote(id, to: folder.id)
        store.setPinned(true, for: id)

        let reloaded = NoteStore(fileURL: file)
        let note = try #require(reloaded.selectedNote)
        #expect(note.id == id && note.text == "10 EUR" && note.tags == ["Travel"])
        #expect(note.pinned && note.folderID == folder.id)
        #expect(reloaded.folders == [folder])
        reloaded.saveFolder(named: "Holiday", id: folder.id)
        #expect(reloaded.folders.first?.name == "Holiday")
        reloaded.removeFolder(folder.id)
        let afterRemoval = NoteStore(fileURL: file)
        #expect(afterRemoval.folders.isEmpty)
        #expect(afterRemoval.selectedNote?.folderID == nil)
        #expect(afterRemoval.selectedNote?.pinned == true)
        #expect(afterRemoval.selectedNote?.id == id)
    }

    @Test("Placing a note or folder before or after another keeps the chosen side")
    @MainActor
    func placingNotesAndFoldersHonoursTheSide() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = NoteStore(fileURL: file)
        store.importText("1", named: "A")
        let a = try #require(store.selectedID)
        store.importText("2", named: "B")
        let b = try #require(store.selectedID)
        store.importText("3", named: "C")
        let c = try #require(store.selectedID)
        let trips = try #require(store.saveFolder(named: "Trips"))
        let budget = try #require(store.saveFolder(named: "Budget"))
        func ids(_ folder: UUID?) -> [UUID] { store.notes.filter { $0.folderID == folder }.map(\.id) }

        let start = ids(nil)
        let movedID = try #require(start.first)
        let target = try #require(start.last)
        #expect(store.placeNote(movedID, relativeTo: target, after: true))
        #expect(ids(nil).last == movedID)
        #expect(store.placeNote(movedID, relativeTo: target, after: false))
        #expect(ids(nil).firstIndex(of: movedID) == ids(nil).firstIndex(of: target).map { $0 - 1 })

        #expect(store.appendNote(a, to: trips))
        #expect(store.appendNote(b, to: trips))
        #expect(ids(trips) == [a, b])
        #expect(store.placeNote(c, relativeTo: a, after: true))
        #expect(ids(trips) == [a, c, b])
        #expect(store.appendNote(c, to: nil))
        #expect(ids(trips) == [a, b])
        #expect(!store.appendNote(a, to: UUID()))

        #expect(store.placeFolder(trips, relativeTo: budget, after: true))
        #expect(store.orderedFolders.map(\.id) == [budget, trips])
        #expect(store.placeFolder(trips, relativeTo: budget, after: false))
        #expect(store.orderedFolders.map(\.id) == [trips, budget])
        #expect(!store.placeFolder(trips, relativeTo: trips, after: true))
    }

    @Test("Manual sidebar order and appearance survive reloading notes and folders")
    @MainActor
    func manualSidebarOrganizationPersists() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = NoteStore(fileURL: file)
        store.importText("10 EUR", named: "Train")
        let train = try #require(store.selectedID)
        store.importText("20 EUR", named: "Hotel")
        let hotel = try #require(store.selectedID)
        let trips = try #require(store.saveFolder(named: "Trips"))
        let budget = try #require(store.saveFolder(named: "Budget"))
        #expect(store.reorderFolder(trips, relativeTo: budget))
        store.moveNote(train, to: trips)
        #expect(store.reorderNote(hotel, relativeTo: train))
        #expect(store.reorderNote(train, relativeTo: hotel))
        let noteStyle = SidebarItemAppearance(symbol: "airplane", color: "teal")
        let folderStyle = SidebarItemAppearance(symbol: "briefcase", color: "violet")
        store.setAppearance(noteStyle, for: train)
        store.setAppearance(folderStyle, for: trips)

        let reopened = NoteStore(fileURL: file)
        #expect(reopened.orderedFolders.map(\.id) == [trips, budget])
        #expect(reopened.orderedFolders.first?.appearance == folderStyle)
        let inTrips = reopened.notes.filter { $0.folderID == trips }
        #expect(inTrips.map(\.id) == [train, hotel])
        #expect(inTrips.first?.appearance == noteStyle)
    }

    @Test("Persisted highlights follow text edits in UTF-16 and never modify the calculation source")
    @MainActor
    func manualNoteHighlightsPersistAndFollowEdits() throws {
        let file = URL.temporaryDirectory.appending(path: "SumlineTests-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = NoteStore(fileURL: file)
        store.importText("🚆 10 EUR\n20 EUR", named: "Trip")
        let id = try #require(store.selectedID)
        store.setHighlights([NoteHighlight(start: 3, end: 9)], for: id)
        store.updateSelected(text: "🚆 110 EUR\n20 EUR")
        store.flush()

        let reopened = NoteStore(fileURL: file)
        let note = try #require(reopened.notes.first { $0.id == id })
        #expect(note.text == "🚆 110 EUR\n20 EUR")
        #expect(note.highlights == [NoteHighlight(start: 3, end: 10)])
    }

    @Test("Spotlight metadata uses only the note title and tags and reopens its stable identifier")
    @MainActor
    func spotlightNoteMetadata() {
        let note = Note(id: UUID(), title: "Budget", text: "Private contents", createdAt: .now, modifiedAt: .now, tags: ["Travel"])
        let item = NoteSpotlightIndex.searchableItem(.init(note: note))
        #expect(item.uniqueIdentifier == note.id.uuidString)
        #expect(item.attributeSet.title == "Budget")
        #expect(item.attributeSet.keywords == ["Travel"])
        #expect(item.attributeSet.contentDescription == nil)
        #expect(item.attributeSet.textContent == nil)

        let activity = NSUserActivity(activityType: CSSearchableItemActionType)
        activity.userInfo = [CSSearchableItemActivityIdentifier: item.uniqueIdentifier]
        #expect(NoteSpotlightIndex.noteID(from: activity) == note.id)
        activity.userInfo = [CSSearchableItemActivityIdentifier: "not a note identifier"]
        #expect(NoteSpotlightIndex.noteID(from: activity) == nil)
    }

    @Test("The widget selects a pinned calculation, preserves its total, and links to the note")
    @MainActor
    func widgetSnapshot() throws {
        let pinned = Note(id: UUID(), title: "Budget", text: "rent = 100 EUR\nfood = 20 EUR\nsum",
                          createdAt: .distantPast, modifiedAt: .distantPast, pinned: true)
        let recent = Note(id: UUID(), title: "Recent", text: "30 EUR", createdAt: .now, modifiedAt: .now)
        let empty = Note(id: UUID(), title: "Empty", text: "// blank", createdAt: .now, modifiedAt: .now, pinned: true)
        let snapshot = try #require(NoteWidgetPublisher.snapshot(
            notes: [recent, pinned, empty], rates: .builtIn, precision: 2, notation: .standard
        ))
        #expect(snapshot.noteID == pinned.id)
        #expect(snapshot.total == "120 EUR")
        #expect(snapshot.rows.map(\.result) == ["100 EUR", "20 EUR"])
        #expect(WidgetSnapshot.noteID(from: snapshot.noteURL) == pinned.id)
        #expect(WidgetSnapshot.noteID(from: URL(fileURLWithPath: "/tmp/notes.sumline")) == nil)
    }

    @Test("Editor line frames match the engine's lines, including wrapped and trailing empty lines", arguments: [
        "", "1 + 1", "1 + 1\n", "a = 1\n\nb = 2\n" + String(repeating: "1 + ", count: 60) + "1\nsum"
    ])
    @MainActor
    func editorLineFramesMatchEngine(_ source: String) {
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 240, height: 400))
        textView.string = source
        let frames = GhostTextEditor.lineFrames(of: textView)
        #expect(frames.count == engine.evaluate(document: source).count)
        #expect(zip(frames, frames.dropFirst()).allSatisfy { $0.minY < $1.minY })
        if let wrapped = frames.dropFirst(3).first, frames.count == 5 {
            #expect(frames[4].minY - wrapped.minY > wrapped.height * 2)
        }
    }

    @Test("Menu-bar clipboard requests remain ordered until consumed")
    @MainActor
    func commandCenterRetainsPendingClipboardAction() throws {
        let center = SumlineCommandCenter()
        center.request(.scenario)
        center.request(.note)
        let first = try #require(center.pendingClipboardRequest)
        #expect(first.action == .scenario)

        center.consume(.init(action: .note))
        #expect(center.pendingClipboardRequest == first)

        center.consume(first)
        #expect(center.pendingClipboardRequest?.action == .note)
        let second = try #require(center.pendingClipboardRequest)
        center.consume(second)
        #expect(center.pendingClipboardRequest == nil)
    }

    @Test("Legacy notes decode without generated metadata")
    func legacyNoteDecoding() throws {
        let id = UUID()
        let date = Date(timeIntervalSince1970: 1_000)
        let legacy: [String: Any] = [
            "id": id.uuidString,
            "title": "Legacy",
            "text": "2 + 2",
            "createdAt": date.timeIntervalSinceReferenceDate,
            "modifiedAt": date.timeIntervalSinceReferenceDate
        ]
        let data = try JSONSerialization.data(withJSONObject: legacy)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .deferredToDate
        let note = try decoder.decode(Note.self, from: data)
        #expect(note.summary.isEmpty)
        #expect(note.tags.isEmpty)
    }

    @Test("Deterministic parser fuzz corpus never emits non-finite values")
    func parserFuzzCorpus() {
        let alphabet = Array("0123456789+-*/^().,%@ abcdef_$€£")
        var state: UInt64 = 0x4E554D41
        for _ in 0..<2_000 {
            state = state &* 6_364_136_223_846_793_005 &+ 1
            let length = Int((state >> 32) % 48)
            var source = ""
            for _ in 0..<length {
                state = state &* 6_364_136_223_846_793_005 &+ 1
                source.append(alphabet[Int((state >> 32) % UInt64(alphabet.count))])
            }
            for line in engine.evaluate(document: source) {
                #expect(line.result?.amount.isFinite != false)
            }
        }
    }

    @Test("A cancelled AI operation cannot overwrite a newer result")
    @MainActor
    func aiControllerSuppressesStaleCompletion() async throws {
        let controller = SumlineAIController(provider: ControllerTestProvider())
        let box = ControllerResultBox()
        let snapshot = SumlineDocumentSnapshot(text: "", lines: [], noteTitle: "")

        controller.propose(request: "slow", document: snapshot) { proposal in
            box.values.append(proposal.rationale)
        }
        controller.propose(request: "fast", document: snapshot) { proposal in
            box.values.append(proposal.rationale)
        }

        try await Task.sleep(for: .milliseconds(180))
        #expect(box.values == ["fast"])
        #expect(controller.isWorking == false)
        #expect(controller.errorMessage == nil)
    }

    @Test("Cancelling AI work clears busy state and suppresses completion")
    @MainActor
    func aiControllerCancellation() async throws {
        let controller = SumlineAIController(provider: ControllerTestProvider())
        let box = ControllerResultBox()
        controller.propose(
            request: "slow",
            document: .init(text: "", lines: [], noteTitle: "")
        ) { _ in box.values.append("unexpected") }

        controller.cancel()
        try await Task.sleep(for: .milliseconds(150))
        #expect(box.values.isEmpty)
        #expect(controller.isWorking == false)
    }

    @Test("Receipt importer rejects an unreadable PDF")
    func receiptImporterRejectsUnreadablePDF() async throws {
        let url = FileManager.default.temporaryDirectory
            .appending(path: "sumline-unreadable-\(UUID().uuidString)")
            .appendingPathExtension("pdf")
        try Data("not a pdf".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        do {
            _ = try await SumlineReceiptService().extract(from: url)
            Issue.record("Expected an unreadable-document error")
        } catch let error as SumlineReceiptError {
            #expect(error == .unreadableDocument)
        } catch {
            Issue.record("Unexpected error: \(error)")
        }
    }

    @Test("Receipt formatter creates deterministic, parseable lines")
    func receiptFormatterProducesSafeSource() {
        let receipt = SumlineReceipt(
            merchant: "Cafe\n# injected",
            currency: "eur",
            subtotal: 7,
            tax: 0.7,
            total: 7.7,
            items: [
                .init(name: "Tea: large", quantity: 2, unitPrice: 3.5, total: nil),
                .init(name: "Cake", quantity: 1, unitPrice: 0.7, total: 0.7)
            ]
        )
        let source = SumlineReceiptNoteFormatter.source(for: receipt)
        let lines = engine.evaluate(document: source)
        #expect(source.contains("\n# injected") == false)
        #expect(lines.filter { $0.source.hasPrefix("//") == false && $0.source.hasPrefix("#") == false }.allSatisfy { $0.message == nil })
        #expect(lines.last?.result == CalculationValue(amount: 7.7, unit: .eur))
    }

    @Test("Explains errors precisely instead of a generic message", arguments: [
        ("per person = 12 / 3", "Variable names can’t contain spaces. Try per_person."),
        ("broken = 5 +", "Missing a number after +."),
        ("2 *", "Missing a number after *."),
        ("(2 + 3", "Missing a closing parenthesis."),
        ("sqrt(16", "Missing a closing parenthesis.")
    ])
    func explainsErrorsPrecisely(_ source: String, _ message: String) {
        let line = engine.evaluate(document: source)[0]
        #expect(line.result == nil)
        #expect(line.message == message)
    }

    @Test("Lines that use a failed variable point at the line that broke it")
    func pointsAtFailedDependency() {
        let lines = engine.evaluate(document: "hotel = 3 * 120 EUR\nfuel = 450 km + 3 h\ntotal = hotel + fuel\ntotal in USD\ntotal - 10%")
        #expect(lines[0].result == CalculationValue(amount: 360, unit: .eur))
        #expect(lines[1].message == CalculatorError.incompatibleUnits.localizedDescription)
        #expect(lines[2].message == "Depends on fuel, which has an error on line 2.")
        // Used to show nothing: the line looked like plain text.
        #expect(lines[3].message == "Depends on total, which has an error on line 3.")
        #expect(lines[4].message == "Depends on total, which has an error on line 3.")
    }

    @Test("Obvious fixes are made locally and only when the engine accepts them", arguments: [
        ("broken = 5 +", "", "broken = 5"),
        ("per person = total / 3", "total = 12", "per_person = total / 3"),
        ("(2 + 3", "", "(2 + 3)"),
        ("sqrt(16", "", "sqrt(16)"),
        ("fuel = 450 km * 0.08 EUR", "", "fuel = 450 km * 0.08 EUR/km"),
        ("3 h * 40 eur", "", "3 h * 40 eur/h"),
        ("tickets + tic", "tickets = 4 * 12 EUR", "tickets + tickets")
    ])
    func makesLocalFixes(_ source: String, _ preceding: String, _ expected: String) {
        #expect(SumlineAIService.localFix(for: source, after: preceding) == expected)
    }

    @Test("No local fix when the repaired line still fails", arguments: [
        ("fuel = 450 km + 3 h", ""),
        ("per person = total / 3", ""),
        ("2 @ 3", "")
    ])
    func skipsUnfixableLines(_ source: String, _ preceding: String) {
        #expect(SumlineAIService.localFix(for: source, after: preceding) == nil)
    }

    @Test("Compound units multiply, divide, cancel and convert", arguments: [
        ("450 km * 0.08 EUR/km", "36 EUR"),
        ("450 km * 0.08 EUR", "36 km·EUR"),
        ("3 m * 4 m", "12 m²"),
        ("100 km / 2 h", "50 km/h"),
        ("80 km/h in mph", "49.7097 mi/h"),
        ("0.08 EUR/km * 3 mi", "0.3862 EUR"),
        ("1.9 EUR/L * 40 L", "76 EUR"),
        ("2 ha * 2", "4 ha"),
        ("(3 m)^2", "9 m²"),
        ("600 km / 20 L", "30 km/L"),
        ("12 m2 / 3 m", "4 m")
    ])
    func compoundUnits(_ source: String, _ expected: String) {
        let line = engine.evaluate(document: source)[0]
        #expect(line.message == nil)
        #expect(line.displayResult == expected)
    }

    @Test("Incompatible compound units still fail", arguments: ["30 °C * 2 m", "5 km + 3 h", "10 EUR/km + 2 h"])
    func incompatibleCompoundUnits(_ source: String) {
        #expect(engine.evaluate(document: source)[0].message == CalculatorError.incompatibleUnits.localizedDescription)
    }

    @Test("A currency times another quantity is flagged as suspicious")
    func flagsSuspiciousUnits() {
        let lines = engine.evaluate(document: "450 km * 0.08 EUR\n450 km * 0.08 EUR/km\n3 m * 4 m")
        #expect(lines.map { $0.result?.units.isSuspicious } == [true, false, false])
    }

    @Test("A unit word alone is not a value outside * and /")
    func bareUnitsStayText() {
        #expect(engine.evaluate(document: "pounds of flour")[0].message == nil)
        #expect(engine.evaluate(document: "pounds of flour")[0].result == nil)
    }

    @Test("Rule completion finishes names already in the note", arguments: [
        (["hotel = 120 EUR", "total = hot"], 1, "el"),
        (["total = 5", "2 * to"], 1, "tal"),
        (["3 kilometers", "2 kilo"], 1, "meters"),
        (["hotel = 1", "h"], 1, nil),
        (["hotel = 1", "2 + x"], 1, nil),
        (["2 + par", "parking = 6"], 0, nil)
    ] as [([String], Int, String?)])
    func ruleCompletion(_ sources: [String], _ index: Int, _ expected: String?) {
        #expect(SumlinePredictionRules.ruleCompletion(for: sources[index], in: sources, at: index) == expected)
    }

    @Test("A completion is checked in place, not only on the last line")
    func validatesCompletionMidNote() {
        let sources = ["x = 2", "x *", "y = 1"]
        #expect(SumlinePredictionRules.isDeterministicallyValid(" 3", at: 1, in: sources))
        #expect(SumlinePredictionRules.isDeterministicallyValid(" 3 EUR * 2 km", at: 1, in: sources) == false, "suspicious units")
    }

    @Test("Lines with odd units are offered a rewrite")
    func marksLinesNeedingRewrite() {
        let lines = engine.evaluate(document: "450 km * 0.08 EUR\n5 km + 3 h\n450 km * 0.08 EUR/km")
        #expect(lines.map(\.needsRewrite) == [true, true, false])
    }

    @Test("Fix All repairs every broken or odd-unit line with local fixes")
    func fixAllUsesLocalFixes() async throws {
        let preview = try #require(try await SumlineAIService().fixAll(document: "broken = 5 +\nfuel = 450 km * 0.08 EUR\nok = 2"))
        #expect(preview.text == "broken = 5\nfuel = 450 km * 0.08 EUR/km\nok = 2")
        #expect(preview.changedLines == [0, 1])
    }

    @Test("The Fix chip repairs only its own line")
    func fixOneLineLeavesTheOthers() async throws {
        let note = "broken = 5 +\nfuel = 450 km * 0.08 EUR\nok = 2"
        let service = SumlineAIService()
        let first = try #require(try await service.fixAll(document: note, only: [0]))
        #expect(first.text == "broken = 5\nfuel = 450 km * 0.08 EUR\nok = 2")
        #expect(first.changedLines == [0])
        #expect(try await service.fixAll(document: note, only: [2]) == nil)
    }

    @Test("A line that only depends on a broken one is not a root error")
    func dependentLinesAreNotRootErrors() {
        let lines = engine.evaluate(document: "fuel = 450 km + 3 h\ntotal = fuel * 2\nok = 4")
        #expect(lines.map(\.isRootError) == [true, false, false])
    }

    @Test("Model fixes may not invent numbers")
    func fixesKeepTheLineNumbers() {
        #expect(SumlineAIService.addsNoNumbers("tickets + tickets", to: "tickets + tic"))
        #expect(SumlineAIService.addsNoNumbers("tickets + 4 EUR", to: "tickets + tic") == false)
        #expect(SumlineAIService.addsNoNumbers("450 km * 0.08 EUR/km", to: "450 km * 0.08 EUR"))
    }

    @Test("Tidy Up must keep every result the note had")
    func tidyUpKeepsResults() {
        let before = engine.evaluate(document: "x = 2\ny = 3\nx * y")
        #expect(SumlineAIService.preservesResults(of: before, in: ["# Totals", "price = 2", "count = 3", "total = price * count"]))
        #expect(SumlineAIService.preservesResults(of: before, in: ["price = 2", "count = 4", "total = price * count"]) == false)
    }

    @Test("Show which: the lines whose result Tidy Up would have changed")
    func tidyUpNamesTheLinesItWouldChange() {
        let before = engine.evaluate(document: "x = 2\ny = 3\nx * y")
        #expect(SumlineAIService.lostResultLines(of: before, in: ["price = 2", "count = 4", "total = price * count"]) == [1, 2])
        #expect(SumlineAIService.lostResultLines(of: before, in: ["# Totals", "price = 2", "count = 3", "total = price * count"]).isEmpty)
    }

    @Test("Tidy Up stopped says how many results, in the singular too")
    func tidyUpStoppedCountsResults() {
        #expect(SumToolsNoticeCard.resultsText(count: 2) == "It would have changed 2 results, so the note was left as it is.")
        #expect(SumToolsNoticeCard.resultsText(count: 1) == "It would have changed 1 result, so the note was left as it is.")
        #expect(SumToolsNoticeCard.resultsText(count: 0) == "It would have changed some results, so the note was left as it is.")
    }

    @Test("A failed reassignment does not keep the old value")
    func failedReassignmentDropsOldValue() {
        let lines = engine.evaluate(document: "x = 5\nx = 5 +\nx * 2\nx = 3\nx * 2")
        #expect(lines[2].message == "Depends on x, which has an error on line 2.")
        #expect(lines[4].result == CalculationValue(amount: 6, unit: nil))
    }

    @Test("Reads 0b/0o/0x numbers and shows results in another base or in scientific notation")
    func basesAndScientific() {
        let lines = engine.evaluate(document: "0b110111011\n0o1435343 in hex\n5 300 in sci\n255 in binary\nx = -0xff in oct\n1.5 in hex\nx / 2\n0B")
        #expect(lines[0].displayResult == "443")
        #expect(lines[1].displayResult == "0x63AE3")
        #expect(lines[2].result?.amount == 5300)
        #expect(lines[2].displayResult == 5.3.formatted() + " × 10³")
        let small = engine.evaluate(document: "-0.000125 in sci\n99999.99999 in sci\n0 in sci")
        #expect(small[0].displayResult == (-1.25).formatted() + " × 10⁻⁴")
        // The mantissa rounds up to 10, so it carries into the exponent.
        #expect(small[1].displayResult == "1 × 10⁵")
        #expect(small[2].displayResult == "0")
        #expect(lines[3].displayResult == "0b11111111")
        #expect(lines[4].displayResult == "-0o377")
        #expect(lines[5].displayResult == "0x1.8")
        // x keeps its value, not its format, so halving -255 shows as decimal.
        #expect(lines[6].displayResult == (-127.5).formatted(.number.precision(.fractionLength(0...4))))
        let fractions = engine.evaluate(document: "-2.25 in bin\n0.5 in oct\n0.1 in hex\n10^30 in hex")
        #expect(fractions[0].displayResult == "-0b10.01")
        #expect(fractions[1].displayResult == "0o0.4")
        #expect(fractions[2].displayResult == "0x0.1999")
        #expect(fractions[3].result?.amount == 1e30)
        #expect(lines[7].result == CalculationValue(amount: 0, unit: .byte))
    }

    @Test("root(n, x) takes the degree first; a comma with a space separates arguments", arguments: [
        ("root(3, 27)", 3.0), ("root(2, 16)", 4), ("root(3, -8)", -2), ("root(4, 1,000)", 1000.0.squareRoot().squareRoot()),
        ("root 16", 4), ("root(3, 3,5 * 2)", Foundation.pow(7.0, 1.0 / 3))
    ])
    func rootWithDegree(_ source: String, _ expected: Double) throws {
        let result = try #require(engine.evaluate(document: source)[0].result)
        #expect(abs(result.amount - expected) < 1e-9)
    }

    @Test("root errors and commas outside functions", arguments: ["root(0, 5)", "root(2, -4)", "root(2, 4 kg)", "3, 5", "sqrt(4, 2)"])
    func rootErrors(_ source: String) {
        #expect(engine.evaluate(document: source)[0].result == nil)
    }

    @Test("fromunix turns seconds since 1970 into a local date and time")
    func fromUnix() throws {
        let lines = engine.evaluate(document: "fromunix 1700000000\nfromunix(0)\nfromunix 5 kg\nfromunix = 2")
        let result = try #require(lines[0].result)
        #expect(result.date == Date(timeIntervalSince1970: 1_700_000_000))
        #expect(lines[0].displayResult == Date(timeIntervalSince1970: 1_700_000_000).formatted(date: .abbreviated, time: .shortened))
        #expect(lines[1].result?.date == Date(timeIntervalSince1970: 0))
        #expect(lines[2].result == nil)
        #expect(lines[3].message == CalculatorError.reservedName("fromunix").localizedDescription)
    }

    @Test("Bitwise operators bind looser than + -, as in C", arguments: [
        ("6 & 3", 2.0), ("6 | 3", 7), ("6 xor 3", 5), ("1 << 4", 16), ("256 >> 2", 64), ("-8 >> 1", -4),
        ("1 + 2 & 3", 3), ("1 << 2 + 1", 8), ("1 | 2 xor 3 & 4", 3), ("(1 | 2) * 2", 6), ("0b1100 & 0b1010", 8),
        ("sqrt(16 | 9)", 5)
    ])
    func bitwise(_ source: String, _ expected: Double) throws {
        #expect(try #require(engine.evaluate(document: source)[0].result).amount == expected)
    }

    @Test("Bitwise results show in other bases; fractions, units and 64-bit overflow are errors")
    func bitwiseFormatsAndErrors() {
        let lines = engine.evaluate(document: "0xF0 | 0x0F in hex\n0b1100 xor 0b1010 in bin\n1.5 & 1\n5 kg | 1\n1 << 64\n1 << 63\n2^63 & 1\n5 &\n2 < 3")
        #expect(lines[0].displayResult == "0xFF")
        #expect(lines[1].displayResult == "0b110")
        #expect(lines[2].message == CalculatorError.bitwiseNeedsWholeNumbers.localizedDescription)
        #expect(lines[3].message == CalculatorError.bitwiseNeedsWholeNumbers.localizedDescription)
        #expect(lines[4].message == CalculatorError.bitwiseOverflow.localizedDescription)
        #expect(lines[5].message == CalculatorError.bitwiseOverflow.localizedDescription)
        #expect(lines[6].message == CalculatorError.bitwiseOverflow.localizedDescription)
        #expect(lines[7].message == "Missing a number after &.")
        #expect(lines[8].result == nil)
    }

    @Test("SI prefixes: case decides m vs M, and a prefix needs a known unit after it", arguments: [
        ("5 Mm in km", 5_000.0, UnitIdentifier?.some(.kilometer)), ("5 mm in m", 0.005, .meter), ("2M", 2_000_000, nil),
        ("2m in cm", 200, .centimeter), ("500 nm in µm", 0.5, .micrometer), ("3 μm in nm", 3_000, .nanometer),
        ("250 mg in g", 0.25, .gram), ("2 Mg in kg", 2_000, .kilogram), ("1500 ms in s", 1.5, .second),
        ("1 Ms in days", 11.574074074074074, .day), ("2 kL in l", 2_000, .liter), ("1 ML in kL", 1_000, .kiloliter),
        ("3 nanometres in nm", 3, .nanometer), ("2 kiloseconds in min", 33.333333333333336, .minute),
        ("1 pint in ml", 473.176473, .milliliter), ("16 fl oz in pint", 1, .pint), ("2 floz in ml", 59.147059125, .milliliter)
    ])
    func siPrefixes(_ source: String, _ expected: Double, _ unit: UnitIdentifier?) throws {
        let result = try #require(engine.evaluate(document: source).last?.result)
        #expect(abs(result.amount - expected) < 1e-9 * max(1, abs(expected)))
        #expect(result.unit == unit)
    }

    @Test("b is a bit and B a byte; KiB and friends are binary", arguments: [
        ("8 bit in B", 1.0, UnitIdentifier.byte), ("1 MB in Mb", 8, .megabit), ("100 mb in MB", 12.5, .megabyte),
        ("1 Gbit in MB", 125, .megabyte), ("1 KiB in B", 1_024, .byte), ("1 GiB in MiB", 1_024, .mebibyte),
        ("1 TiB in GB", 1_099.511627776, .gigabyte), ("2 kb in bit", 2_000, .bit), ("1 kB in b", 8_000, .bit)
    ])
    func bitsAndBytes(_ source: String, _ expected: Double, _ unit: UnitIdentifier) throws {
        let result = try #require(engine.evaluate(document: source).last?.result)
        #expect(abs(result.amount - expected) < 1e-9 * max(1, abs(expected)))
        #expect(result.unit == unit)
    }

    @Test("em and ppi come from Settings: em is pixels, ppi links px to physical lengths")
    func emAndPPI() throws {
        let lines = CalculatorEngine(emPixels: 16, ppi: 96).evaluate(document: "2 em in px\n96 px in in\n1 cm in px\n24 px in em\n5 cm + 96 px\n2 em in cm")
        #expect(lines[0].result == CalculationValue(amount: 32, unit: .pixel))
        #expect(abs((lines[1].result?.amount ?? 0) - 1) < 1e-12)
        #expect(abs((lines[2].result?.amount ?? 0) - 96 / 2.54) < 1e-9)
        #expect(lines[3].result == CalculationValue(amount: 1.5, unit: .em))
        #expect(abs((lines[4].result?.amount ?? 0) - 7.54) < 1e-9)
        #expect(abs((lines[5].result?.amount ?? 0) - 32 * 2.54 / 96) < 1e-9)
        let retina = CalculatorEngine(emPixels: 20, ppi: 326).evaluate(document: "1 em in px\n326 px in in")
        #expect(retina[0].result?.amount == 20)
        #expect(abs((retina[1].result?.amount ?? 0) - 1) < 1e-12)
        #expect(engine.evaluate(document: "5 px in kg")[0].message == CalculatorError.incompatibleUnits.localizedDescription)
    }

    @Test("New unit symbols display as written and are reserved names", arguments: ["ms = 2", "em = 1", "bit = 3", "Mm = 4"])
    func newUnitsAreReserved(_ source: String) {
        #expect(engine.evaluate(document: source)[0].message?.contains("reserved") == true)
    }

    @Test("Display symbols for new units")
    func newUnitDisplay() {
        let lines = engine.evaluate(document: "5 Mm\n3 µg\n2 KiB\n4 Mbit\n1 fl oz")
        #expect(lines.map { $0.displayResult ?? "" } == ["5 Mm", "3 µg", "2 KiB", "4 Mbit", "1 fl oz"])
    }

    @Test("Every ECB currency, with names and symbols before or after the amount", arguments: [
        ("100 RON in EUR", 20.0, UnitIdentifier.eur), ("145 ISK in EUR", 1, .eur), ("48 TRY in EUR", 1, .eur),
        ("10 ₺ in TRY", 10, .try), ("₪39 in EUR", 10, .eur), ("37.5 baht in EUR", 1, .eur), ("฿75 in EUR", 2, .eur),
        ("₱66 in EUR", 1, .eur), ("18 800 IDR in EUR", 1, .eur), ("4.9 MYR in ringgit", 4.9, .myr),
        ("5 €", 5, .eur), ("100¥", 100, .jpy), ("₹910 in EUR", 10, .eur), ("₩1 480 in EUR", 1, .eur),
        ("2 sterling in GBP", 2, .gbp), ("3 yuan", 3, .cny), ("10 zł", 10, .pln), ("1 EUR in BGN", 1.95583, .bgn),
        ("5 pounds in kg", 2.26796185, .kilogram)
    ])
    func allECBCurrencies(_ source: String, _ expected: Double, _ unit: UnitIdentifier) throws {
        let result = try #require(engine.evaluate(document: source).last?.result)
        #expect(abs(result.amount - expected) < 1e-6 * max(1, abs(expected)))
        #expect(result.unit == unit)
    }

    @Test("The lev keeps its fixed euro rate even with live ECB rates that no longer list it")
    func bulgarianLevIsFixed() throws {
        let xml = "<Cube time='2026-11-03'><Cube currency='RON' rate='5.08'/><Cube currency='USD' rate='1.16'/></Cube>"
        let rates = try #require(CurrencyRates.parseECB(xml))
        let lines = CalculatorEngine(rates: rates).evaluate(document: "195.583 BGN in EUR\n5.08 RON in EUR\n1 THB in EUR")
        #expect(abs((lines[0].result?.amount ?? 0) - 100) < 1e-9)
        #expect(abs((lines[1].result?.amount ?? 0) - 1) < 1e-9)
        #expect(lines[2].message == CalculatorError.missingRate("THB").localizedDescription)
    }

    @Test("Crypto prices from CoinGecko convert through EUR, like any currency")
    func cryptoConvertsThroughEuro() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let json = Data(#"{"bitcoin":{"eur":60000},"ethereum":{"eur":3000},"dogecoin":{"eur":0.15},"unknown":{"eur":5}}"#.utf8)
        let crypto = try #require(CurrencyRates.parseCoinGecko(json, at: now))
        let rates = CurrencyRates(perEuro: ["usd": 1.2], date: now, source: "ECB", isStale: false).merged(with: crypto, asOf: now)
        let lines = CalculatorEngine(rates: rates).evaluate(document: "1 BTC in USD\n2 ETH in BTC\n₿0.5 in EUR\n1000 doge in EUR\n1 SOL in EUR\n3 bitcoin")
        #expect(abs((lines[0].result?.amount ?? 0) - 72_000) < 1e-6)
        #expect(lines[0].result?.usedRates == true)
        #expect(abs((lines[1].result?.amount ?? 0) - 0.1) < 1e-12)
        #expect(abs((lines[2].result?.amount ?? 0) - 30_000) < 1e-6)
        #expect(abs((lines[3].result?.amount ?? 0) - 150) < 1e-9)
        #expect(lines[4].message == CalculatorError.missingRate("SOL").localizedDescription, "no price is ever made up")
        #expect(lines[5].displayResult == "3 BTC")
        // Built-in rates carry no crypto at all.
        #expect(engine.evaluate(document: "1 BTC in EUR")[0].message == CalculatorError.missingRate("BTC").localizedDescription)
        #expect(CurrencyRates.parseCoinGecko(Data("not json".utf8), at: now) == nil)
    }

    @Test("Crypto prices are marked ≈ after an hour and dropped after a day")
    func cryptoStaleness() {
        let fetched = Date(timeIntervalSince1970: 1_800_000_000)
        let fiat = CurrencyRates(perEuro: ["usd": 1.2], date: fetched, source: "ECB", isStale: false)
        let crypto = CurrencyRates(perEuro: ["btc": 1.0 / 60_000], date: fetched, source: "CoinGecko", isStale: false)
        #expect(fiat.merged(with: crypto, asOf: fetched.addingTimeInterval(600)).isStale == false)
        #expect(fiat.merged(with: crypto, asOf: fetched.addingTimeInterval(7_200)).isStale == true)
        #expect(fiat.merged(with: crypto, asOf: fetched.addingTimeInterval(7_200)).perEuro["btc"] != nil)
        #expect(fiat.merged(with: crypto, asOf: fetched.addingTimeInterval(90_000)) == fiat)
        #expect(fiat.merged(with: crypto, asOf: fetched).summary.contains("CoinGecko"))
    }

    @Test("Only notes that name a coin ask for crypto prices", arguments: [
        ("1 BTC in EUR", true), ("₿2", true), ("x = 3 bitcoin", true), ("5 EUR in USD", false), ("Bitcoin notes", true), ("sold 3", false)
    ])
    func detectsCryptoUse(_ source: String, _ expected: Bool) {
        #expect(CalculatorEngine.usesCrypto(source) == expected)
    }

    @MainActor
    @Test("The crypto store asks at most every 5 minutes and keeps nothing on failure")
    func cryptoStoreWithSimulatedNetwork() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let calls = OSAllocatedUnfairLock(initialState: [URL]())
        let failing = CurrencyRateStore(cacheURL: folder.appending(path: "r.json"), cryptoCacheURL: folder.appending(path: "c.json")) { request in
            calls.withLock { $0.append(request.url!) }
            throw URLError(.notConnectedToInternet)
        }
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        await failing.refreshCryptoIfNeeded(now: start)
        #expect(failing.current.perEuro["btc"] == nil)
        #expect(calls.withLock { $0.count } == 1)
        #expect(calls.withLock { $0.first?.host() } == "api.coingecko.com")

        let json = Data(#"{"bitcoin":{"eur":60000}}"#.utf8)
        let store = CurrencyRateStore(cacheURL: folder.appending(path: "r.json"), cryptoCacheURL: folder.appending(path: "c.json")) { request in
            calls.withLock { $0.append(request.url!) }
            return (json, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        await store.refreshCryptoIfNeeded(now: start)
        await store.refreshCryptoIfNeeded(now: start.addingTimeInterval(60))
        #expect(calls.withLock { $0.count } == 2, "the second request within 5 minutes is skipped")
        #expect(store.current.perEuro["btc"] == 1.0 / 60_000)
        await store.refreshCryptoIfNeeded(now: start.addingTimeInterval(301))
        #expect(calls.withLock { $0.count } == 3)

        // A fresh launch reads the cached prices without touching the network.
        let relaunched = CurrencyRateStore(cacheURL: folder.appending(path: "r.json"), cryptoCacheURL: folder.appending(path: "c.json")) { _ in
            throw URLError(.notConnectedToInternet)
        }
        #expect(relaunched.current.perEuro["btc"] == 1.0 / 60_000)
    }

    @Test("A space groups thousands only in strict 3-digit groups")
    func spaceThousands() {
        let lines = engine.evaluate(document: "1 000 000 + 1\n12 34\n1234 567")
        #expect(lines[0].result?.amount == 1_000_001)
        #expect(lines[1].result == nil)
        #expect(lines[2].result == nil)
    }
}

@MainActor
private final class ControllerResultBox {
    var values: [String] = []
}

private struct ControllerTestProvider: SumlineAIProviding {
    nonisolated func availability() -> SumlineAIAvailability { .available }

    nonisolated func propose(request: String, document: SumlineDocumentSnapshot) async throws -> SumlineProposal {
        if request == "slow" {
            try? await Task.sleep(for: .milliseconds(100))
        }
        return SumlineProposal(lines: ["1 + 1"], rationale: request, source: .localFallback)
    }

    nonisolated func explain(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineExplanation {
        .init(summary: "test", steps: [], source: .localFallback)
    }

    nonisolated func correct(line: CalculationLine, document: SumlineDocumentSnapshot) async throws -> SumlineProposal {
        .init(lines: [line.source], rationale: "test", source: .localFallback)
    }

    nonisolated func metadata(for text: String) async throws -> SumlineNoteMetadata { .empty }
    nonisolated func predictCompletion(for document: String, line: Int) async throws -> SumlinePrediction? { nil }
}

struct SubtotalAndFunctionTests {
    private let engine = CalculatorEngine(functionLibrary: "")

    @Test("subtotal sums its section; total sums the subtotals across blank lines")
    func subtotalsAndTotal() {
        let lines = engine.evaluate(document: "# Food\n10 EUR\n20 EUR\nsubtotal\n\n# Travel\n5 EUR\nsubtotal\n\ntotal")
        #expect(lines[3].result == CalculationValue(amount: 30, unit: .eur))
        #expect(lines[7].result == CalculationValue(amount: 5, unit: .eur))
        #expect(lines[9].result == CalculationValue(amount: 35, unit: .eur))
    }

    @Test("A second subtotal under the same heading starts after the first; sum skips subtotals")
    func subtotalRestartsAfterSubtotal() {
        let lines = engine.evaluate(document: "1\n2\nsubtotal\n4\nsubtotal\nsum")
        #expect(lines[2].result?.amount == 3)
        #expect(lines[4].result?.amount == 4)
        #expect(lines[5].result?.amount == 7)
    }

    @Test("Without subtotals, total still sums the block")
    func totalWithoutSubtotals() {
        let lines = engine.evaluate(document: "2\n3\ntotal")
        #expect(lines[2].result?.amount == 5)
    }

    @Test("Note functions take several arguments and see earlier variables")
    func noteFunctions() {
        let lines = engine.evaluate(document: "rate = 2\narea(w, h) = w * h * rate\narea(3 m, 4)\nlabel: area(1, 1) + 1")
        #expect(lines[1].result == nil && lines[1].message == nil)
        #expect(lines[2].result == CalculationValue(amount: 24, unit: .meter))
        #expect(lines[3].result?.amount == 3)
    }

    @Test("A note function overrides a global one; the global one works everywhere else")
    func noteFunctionWinsOverGlobal() {
        let engine = CalculatorEngine(functionLibrary: "// mine\nvat(x) = x * 1.22")
        #expect(engine.evaluate(document: "vat(100)")[0].result?.amount == 122)
        #expect(engine.evaluate(document: "vat(x) = x * 1.1\nvat(100)")[1].result?.amount.rounded() == 110)
    }

    @Test("Recursion, wrong arity and reserved names are errors", arguments: [
        ("f(x) = f(x)\nf(1)", CalculatorError.recursiveFunction("f")),
        ("f(x) = q(x)\nq(x) = f(x)\nq(1)", CalculatorError.recursiveFunction("q")),
        ("f(x, y) = x + y\nf(1)", CalculatorError.wrongArgumentCount(name: "f", expected: 2)),
        ("sqrt(x) = x\n1", CalculatorError.reservedName("sqrt")),
        ("km(x) = x\n1", CalculatorError.reservedName("km")),
    ])
    func functionErrors(document: String, error: CalculatorError) {
        let lines = engine.evaluate(document: document)
        #expect(lines.contains { $0.message == error.localizedDescription }, "\(lines.map(\.message))")
    }

    @Test("A global library with a reserved name ignores that line")
    func libraryIgnoresReserved() {
        let engine = CalculatorEngine(functionLibrary: "sqrt(x) = x\ndouble(x) = x * 2")
        #expect(engine.evaluate(document: "sqrt(16)")[0].result?.amount == 4)
        #expect(engine.evaluate(document: "double(4)")[0].result?.amount == 8)
    }
}

struct TemplateAndExportTests {
    @Test("All 13 built-in templates, filled with their example, evaluate without errors")
    func builtInsEvaluate() {
        let templates = TemplateStore.builtIns(in: .main)
        #expect(templates.count == 13)
        let engine = CalculatorEngine(functionLibrary: "")
        for template in templates {
            let example = template.example ?? [:]
            #expect(Set(TemplateFiller.placeholders(in: template.text)) == Set(example.keys), "\(template.id)")
            guard let filled = TemplateFiller.fill(template.text, with: example) else {
                Issue.record("\(template.id) could not be filled")
                continue
            }
            let lines = engine.evaluate(document: filled)
            #expect(lines.allSatisfy { $0.message == nil }, "\(template.id): \(lines.compactMap { line in line.message.map { "\(line.source) → \($0)" } })")
            #expect(lines.contains { $0.result != nil }, "\(template.id)")
        }
    }

    @Test("Filling replaces repeated fields and refuses missing or blank ones")
    func filling() {
        let text = "a = {{Amount}}\nb = {{ Amount }} * {{People}}"
        #expect(TemplateFiller.placeholders(in: text) == ["Amount", "People"])
        #expect(TemplateFiller.fill(text, with: ["Amount": "5 EUR", "People": " 2 "]) == "a = 5 EUR\nb = 5 EUR * 2")
        #expect(TemplateFiller.fill(text, with: ["Amount": "5"]) == nil)
        #expect(TemplateFiller.fill(text, with: ["Amount": "5", "People": "  "]) == nil)
        #expect(TemplateFiller.fill("no fields", with: [:]) == "no fields")
    }

    @Test("User templates are saved to templates.json and load again")
    @MainActor
    func userTemplatesPersist() {
        let file = URL.temporaryDirectory.appending(path: "templates-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = TemplateStore(fileURL: file)
        let saved = store.add(title: "Rent split", text: "Rent = {{Rent}}\nRent / 2")
        let other = store.add(title: "Other", text: "1")
        store.delete(other.id)
        let reloaded = TemplateStore(fileURL: file)
        #expect(reloaded.userTemplates == [saved])
        #expect(reloaded.userTemplates.first?.isBuiltIn == false)
    }

    @Test("The receipt has only calculated rows and uses the note's headline")
    func noteReceipt() {
        let text = "# Lisbon trip\n// example\nflight_cost = 40 EUR\nHotel: 60 EUR\nerror = unknown + 1\ntotal = sum\neach = total / 2"
        let note = Note(id: UUID(), title: "Lisbon trip", text: text, createdAt: .now, modifiedAt: .now)
        let lines = CalculatorEngine(functionLibrary: "").evaluate(document: text)
        let receipt = NoteReceipt(note: note, lines: lines, precision: 2, notation: .standard, ratesAreStale: false)
        #expect(receipt.rows == [.init(label: "flight cost", value: "40 EUR"), .init(label: "Hotel", value: "60 EUR")])
        #expect(receipt.summary == [.init(label: "total", value: "100 EUR"), .init(label: "each", value: "50 EUR")])
        #expect(receipt.plainText.contains("flight cost\t40 EUR"))
        #expect(receipt.plainText.contains("\n\ntotal\t100 EUR\neach\t50 EUR"))
        #expect(!receipt.plainText.contains("unknown"))
    }

    @Test("PDF export uses the receipt and paginates at large text sizes")
    @MainActor
    func pdfExport() throws {
        let text = (1...200).map { "\($0) * 2" }.joined(separator: "\n")
        let note = Note(id: UUID(), title: "Long receipt", text: text, createdAt: .now, modifiedAt: .now)
        let lines = CalculatorEngine(functionLibrary: "").evaluate(document: text)
        let receipt = NoteReceipt(note: note, lines: lines, precision: 2, notation: .standard, ratesAreStale: false)
        let document = try #require(PDFDocument(data: NoteExport.pdf(receipt: receipt, fontSize: 24)))
        #expect(document.pageCount > 1)
        #expect(document.string?.contains(receipt.title) == true)
        #expect(document.string?.contains("200 * 2") == true)
        #expect(document.string?.contains("400") == true)
    }

    @Test("Markdown export keeps headings and turns lines into Expression | Result tables")
    func markdown() {
        let lines = CalculatorEngine(functionLibrary: "").evaluate(document: "#Food\n10 EUR | x\n2 + 2\n\n\n## Notes\nplain words")
        #expect(NoteExport.markdown(lines: lines, precision: 2) == """
        # Food
        | Expression | Result |
        |---|---|
        | `10 EUR \\| x` |  |
        | `2 + 2` | 4 |

        ## Notes
        | Expression | Result |
        |---|---|
        | `plain words` |  |

        """)
    }
}

@Suite(.serialized)
struct SettingsFlagTests {
    /// `-aiEnabled NO` on the command line arrives as the string "NO", not a Bool.
    @Test func aiFlagReadsStringValuesFromLaunchArguments() {
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: SumlineSettings.aiEnabledKey)
        defer { defaults.set(saved, forKey: SumlineSettings.aiEnabledKey) }
        defaults.set("NO", forKey: SumlineSettings.aiEnabledKey)
        #expect(SumlineSettings.isAIEnabled == false)
        defaults.removeObject(forKey: SumlineSettings.aiEnabledKey)
        #expect(SumlineSettings.isAIEnabled)
    }
}
