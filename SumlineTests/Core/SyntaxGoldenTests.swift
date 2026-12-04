import Foundation
import Testing
@testable import Sumline

/// Golden tests: one expectation per example in `docs/Syntax.md`. The PRD §17 acceptance note is
/// `SumlineTests.prdAcceptancePrototype`. Sections of Syntax.md that are not engine behaviour
/// (Templates, Keyboard, click-to-copy) and examples that need live rates are not covered here.
struct SyntaxGoldenTests {
    private let engine = CalculatorEngine()
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    /// The last line of `source` must give `amount` (and `unit`).
    @Test("Syntax.md: arithmetic, bases, bitwise, scales, constants", arguments: [
        ("2 plus 3 minus 1 times 4", 1.0, UnitIdentifier?.none), ("5 and 5", 10, nil), ("5 with 5", 10, nil), ("5 without 2", 3, nil),
        ("5 mul 2", 10, nil), ("10 divide 4", 2.5, nil), ("10 divided by 4", 2.5, nil), ("10 mod 4", 2, nil),
        ("-2^2", -4, nil), ("2^3^2", 512, nil),
        ("1,000", 1_000, nil), ("3,5", 3.5, nil), ("5 300", 5_300, nil), ("1 000 000", 1_000_000, nil),
        ("0b110111011", 443, nil), ("0o1435343", 408_291, nil), ("0x1F", 31, nil),
        ("0o1435343 in hex", 408_291, nil), ("1.5 in hex", 1.5, nil), ("5 300 in sci", 5_300, nil),
        ("0xF0 | 0x0F in hex", 255, nil), ("1 << 4", 16, nil), ("1 << 2 + 1", 8, nil), ("6 & 3", 2, nil), ("6 xor 3", 5, nil), ("8 >> 1", 4, nil),
        ("5k", 5_000, nil), ("2M", 2_000_000, nil), ("3 thousand", 3_000, nil), ("2 million", 2e6, nil),
        ("4 bn", 4e9, nil), ("4 billion", 4e9, nil), ("1 trillion", 1e12, nil), ("2m", 2, .meter),
        ("pi", Double.pi, nil), ("e", M_E, nil)
    ])
    func arithmetic(_ source: String, _ expected: Double, _ unit: UnitIdentifier?) throws {
        let result = try #require(engine.evaluate(document: source, now: now).last?.result)
        #expect(abs(result.amount - expected) < 1e-9)
        #expect(result.unit == unit)
    }

    @Test("Syntax.md: base and scientific display formats")
    func displayFormats() throws {
        #expect(engine.evaluate(document: "1.5 in hex")[0].result?.format == .hexadecimal)
        #expect(engine.evaluate(document: "0xF0 | 0x0F in hex")[0].displayResult == "0xFF")
        #expect(engine.evaluate(document: "1.5 in hex")[0].displayResult == "0x1.8")
        #expect(engine.evaluate(document: "5 300 in sci")[0].displayResult == "5.3 × 10³")
    }

    @Test("Syntax.md: bitwise operators reject fractions and units", arguments: ["1.5 & 1", "1 m | 2"])
    func bitwiseErrors(_ source: String) {
        let line = engine.evaluate(document: source)[0]
        #expect(line.result == nil)
        #expect(line.message != nil)
    }

    @Test("Syntax.md: a time is not split like a label")
    func timeIsNotALabel() {
        // `2:30` has no space after the colon, so it must not be read as the label "2". Documented gap (SUM-006):
        // a bare clock time is not a calculation; it only works with a zone (`9:00 in New York`).
        #expect(engine.evaluate(document: "2:30")[0].result?.amount != 30)
        withKnownIssue { #expect(engine.evaluate(document: "2:30")[0].result?.date != nil) }
    }

    @Test("Syntax.md: text, headings, comments and labels")
    func textAndLabels() throws {
        let lines = engine.evaluate(document: "# Trip budget\n// note\nGroceries\n2 + 2 // note\nPrice: $10\n\"quoted words\" 5 + 5")
        for index in [0, 1, 2] {
            #expect(lines[index].result == nil)
            #expect(lines[index].message == nil)
        }
        #expect(lines[3].result == CalculationValue(amount: 4, unit: nil))
        #expect(lines[4].result == CalculationValue(amount: 10, unit: .usd))
        #expect(lines[5].result == CalculationValue(amount: 10, unit: nil))
    }

    @Test("Syntax.md: variables, case-insensitive names, reserved names")
    func variables() throws {
        let lines = engine.evaluate(document: "People = 2\nHotel = 140 EUR\nHotel * People\nPEOPLE + 1")
        #expect(lines[2].result == CalculationValue(amount: 280, unit: .eur))
        #expect(lines[3].result == CalculationValue(amount: 3, unit: nil))
        let broken = engine.evaluate(document: "x = 1 +\nx * 2")
        #expect(broken[0].message != nil)
        #expect(broken[1].message != nil, "a line using a failed variable reports an error")
    }

    @Test("Syntax.md: percentages", arguments: [
        ("Discount = 10%\n200 EUR - Discount", 180.0, UnitIdentifier?.some(.eur)), ("200 + 10%", 220, nil),
        ("20% of 30 cm", 6, .centimeter), ("10% off $99.99", 89.991, .usd), ("10% on 50", 55, nil),
        ("20% of what is 30 cm", 150, .centimeter)
    ])
    func percentages(_ source: String, _ expected: Double, _ unit: UnitIdentifier?) throws {
        let result = try #require(engine.evaluate(document: source).last?.result)
        #expect(abs(result.amount - expected) < 1e-9)
        #expect(result.unit == unit)
    }

    @Test("Syntax.md: blocks, sum, avg and prev")
    func blocks() throws {
        #expect(engine.evaluate(document: "10\n20\nsum").last?.result?.amount == 30)
        #expect(engine.evaluate(document: "10\n20\ntotal").last?.result?.amount == 30)
        #expect(engine.evaluate(document: "10\n20\navg").last?.result?.amount == 15)
        #expect(engine.evaluate(document: "10\n20\naverage").last?.result?.amount == 15)
        #expect(engine.evaluate(document: "5\nprev").last?.result?.amount == 5)
        // Documented gap (SUM-006): `prev` is a keyword only as a whole line, so it can't be used inside an expression.
        withKnownIssue { #expect(engine.evaluate(document: "5\nprev * 2").last?.result?.amount == 10) }
        #expect(engine.evaluate(document: "10\n\n20\nsum").last?.result?.amount == 20, "sum stops at a blank line")
    }

    @Test("Syntax.md: subtotal and total example")
    func subtotals() throws {
        let lines = engine.evaluate(document: """
        # Food
        Groceries: 120 EUR
        Restaurant: 45 EUR
        subtotal                  // 165 EUR

        # Travel
        Train: 60 EUR
        subtotal                  // 60 EUR

        total                     // 225 EUR
        """)
        #expect(lines[3].result == CalculationValue(amount: 165, unit: .eur))
        #expect(lines[7].result == CalculationValue(amount: 60, unit: .eur))
        #expect(lines[9].result == CalculationValue(amount: 225, unit: .eur))
    }

    @Test("Syntax.md: units, prefixes and families", arguments: [
        ("4 cm in inches", 1.5748031496, UnitIdentifier?.some(.inch)), ("100 °C in °F", 212, .fahrenheit), ("2 GB in MB", 2_000, .megabyte),
        ("5 Mm in km", 5_000, .kilometer), ("5 mm in cm", 0.5, .centimeter), ("5 ms in s", 0.005, .second), ("5 Ms in s", 5e6, .second),
        ("2 nanometres in nm", 2, .nanometer), ("96 px in in", 1, .inch), ("1 em in px", 16, .pixel),
        ("1 KiB in B", 1_024, .byte), ("1 MiB in KiB", 1_024, .kibibyte), ("1 B in bit", 8, .bit),
        ("1 mile in yd", 1_760, .yard), ("1 lb in oz", 16, .ounce), ("1 tonne in kg", 1_000, .kilogram),
        ("1 gal in pint", 8, .pint), ("1 month in days", 30.416666666, .day), ("1 week in days", 7, .day),
        ("1 acre in ft2", 43_560, .squareFoot), ("1 sqm in cm²", 10_000, .squareCentimeter), ("180 deg in rad", Double.pi, .radian),
        ("0 celsius in kelvin", 273.15, .kelvin), ("32 fahrenheit in celsius", 0, .celsius)
    ])
    func units(_ source: String, _ expected: Double, _ unit: UnitIdentifier?) throws {
        let result = try #require(engine.evaluate(document: source).last?.result)
        #expect(abs(result.amount - expected) < 1e-6)
        #expect(result.unit == unit)
    }

    @Test("Syntax.md: currency symbols, names and the fixed BGN rate", arguments: [
        ("€5", UnitIdentifier.eur), ("5 €", .eur), ("£5", .gbp), ("5 sterling", .gbp), ("$5", .usd), ("5 dollars", .usd),
        ("¥5", .jpy), ("5 yen", .jpy), ("5 yuan", .cny), ("5 francs", .chf), ("5 zloty", .pln), ("5 zł", .pln),
        ("₹5", .inr), ("₩5", .krw), ("5 BGN", .bgn)
    ])
    func currencySymbols(_ source: String, _ unit: UnitIdentifier) throws {
        #expect(try #require(engine.evaluate(document: source)[0].result).unit == unit)
    }

    @Test("Syntax.md: BGN converts at the fixed euro rate")
    func bgnFixedRate() throws {
        let result = try #require(engine.evaluate(document: "1.95583 BGN in EUR")[0].result)
        #expect(abs(result.amount - 1) < 1e-9)
    }

    @Test("Syntax.md: pounds is the weight, not the currency")
    func poundsIsWeight() throws {
        #expect(engine.evaluate(document: "5 pounds")[0].result?.unit == .pound)
    }

    @Test("Syntax.md: functions", arguments: [
        ("sqrt 16", 4.0), ("cbrt(27)", 3), ("abs(-3)", 3), ("round(2.6)", 3), ("ceil(2.1)", 3), ("floor(2.9)", 2),
        ("log(100)", 2), ("ln(e)", 1), ("sin 30°", 0.5), ("cos(0)", 1), ("tan(0)", 0), ("asin(1)", Double.pi / 2),
        ("acos(1)", 0), ("atan(1)", Double.pi / 4), ("sinh(0)", 0), ("cosh(0)", 1), ("tanh(0)", 0), ("fact(5)", 120),
        ("root(3, 27)", 3), ("root 16", 4)
    ])
    func functions(_ source: String, _ expected: Double) throws {
        let result = try #require(engine.evaluate(document: source)[0].result)
        #expect(abs(result.amount - expected) < 1e-9)
    }

    @Test("Syntax.md: your own functions")
    func userFunctions() throws {
        let lines = engine.evaluate(document: "area(w, h) = w * h\narea(3 m, 4 m)\nk = 2\nscale(x) = x * k\nscale(5)\nloop(x) = loop(x)\nloop(1)")
        #expect(lines[0].result == nil)
        #expect(lines[0].message == nil, "a definition line shows no result")
        #expect(lines[1].result?.amount == 12)
        #expect(lines[1].result?.units == UnitExpression(.squareMeter))
        #expect(lines[4].result?.amount == 10, "functions can use variables defined above the call")
        #expect(lines[6].result == nil, "a function cannot call itself")
    }

    @Test("Syntax.md: relative dates, Unix timestamps and time zones")
    func dates() throws {
        let calendar = Calendar.current
        func date(_ source: String) -> Date? { engine.evaluate(document: source, now: now)[0].result?.date }
        #expect(date("tomorrow") == calendar.date(byAdding: .day, value: 1, to: now))
        #expect(date("yesterday") == calendar.date(byAdding: .day, value: -1, to: now))
        #expect(date("today - 3 days") == calendar.date(byAdding: .day, value: -3, to: now))
        #expect(date("today + 2 weeks") == calendar.date(byAdding: .day, value: 14, to: now))
        #expect(date("tomorrow + 1 month") == calendar.date(byAdding: .day, value: 1, to: calendar.date(byAdding: .month, value: 1, to: now)!))
        #expect(date("fromunix 1700000000") == Date(timeIntervalSince1970: 1_700_000_000))
        let friday = try #require(date("next friday + 1 week"))
        #expect(calendar.component(.weekday, from: friday) == 6)
        #expect(engine.evaluate(document: "2:30 pm HKT in Berlin", now: now)[0].result?.timeZone?.identifier == "Europe/Berlin")
        #expect(engine.evaluate(document: "9:00 in New York", now: now)[0].result?.timeZone?.identifier == "America/New_York")
        #expect(engine.evaluate(document: "now in Tokyo", now: now)[0].result?.timeZone?.identifier == "Asia/Tokyo")
        #expect(engine.evaluate(document: "now in Europe/Rome", now: now)[0].result?.timeZone?.identifier == "Europe/Rome")
    }
}
