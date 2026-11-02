import Foundation

nonisolated enum UnitFamily: Sendable {
    case currency, length, mass, volume, duration, data, screen, area, angle, temperature
}

nonisolated enum UnitIdentifier: String, CaseIterable, Codable, Sendable {
    // Currencies: rawValue is the ISO 4217 code, converted through `CurrencyRates`.
    case usd, eur, gbp, jpy, chf, cad, aud, cny, sek, nok, dkk, pln, czk, huf, inr, brl, mxn, hkd, sgd, krw, nzd, zar
    case millimeter, centimeter, meter, kilometer, inch, foot, yard, mile
    case gram, kilogram, tonne, ounce, pound
    case milliliter, liter, teaspoon, tablespoon, cup, gallon
    case second, minute, hour, day, week, month, year
    case byte, kilobyte, megabyte, gigabyte, terabyte
    case pixel, point
    case squareCentimeter, squareMeter, squareKilometer, squareFoot, hectare, acre
    case degree, radian
    case celsius, fahrenheit, kelvin

    var family: UnitFamily {
        switch self {
        case .usd, .eur, .gbp, .jpy, .chf, .cad, .aud, .cny, .sek, .nok, .dkk, .pln, .czk, .huf, .inr, .brl, .mxn, .hkd, .sgd, .krw, .nzd, .zar: .currency
        case .millimeter, .centimeter, .meter, .kilometer, .inch, .foot, .yard, .mile: .length
        case .gram, .kilogram, .tonne, .ounce, .pound: .mass
        case .milliliter, .liter, .teaspoon, .tablespoon, .cup, .gallon: .volume
        case .second, .minute, .hour, .day, .week, .month, .year: .duration
        case .byte, .kilobyte, .megabyte, .gigabyte, .terabyte: .data
        case .pixel, .point: .screen
        case .squareCentimeter, .squareMeter, .squareKilometer, .squareFoot, .hectare, .acre: .area
        case .degree, .radian: .angle
        case .celsius, .fahrenheit, .kelvin: .temperature
        }
    }

    var displayName: String {
        switch self {
        case _ where family == .currency: rawValue.uppercased()
        case .millimeter: "mm"; case .centimeter: "cm"; case .meter: "m"; case .kilometer: "km"
        case .inch: "in"; case .foot: "ft"; case .yard: "yd"; case .mile: "mi"
        case .gram: "g"; case .kilogram: "kg"; case .tonne: "t"; case .ounce: "oz"; case .pound: "lb"
        case .milliliter: "ml"; case .liter: "L"; case .teaspoon: "tsp"; case .tablespoon: "tbsp"; case .cup: "cups"; case .gallon: "gal"
        case .second: "s"; case .minute: "min"; case .hour: "h"; case .day: "days"; case .week: "weeks"; case .month: "months"; case .year: "years"
        case .byte: "B"; case .kilobyte: "KB"; case .megabyte: "MB"; case .gigabyte: "GB"; case .terabyte: "TB"
        case .pixel: "px"; case .point: "pt"
        case .squareCentimeter: "cm²"; case .squareMeter: "m²"; case .squareKilometer: "km²"; case .squareFoot: "ft²"; case .hectare: "ha"; case .acre: "ac"
        case .degree: "°"; case .radian: "rad"
        case .celsius: "°C"; case .fahrenheit: "°F"; case .kelvin: "K"
        default: rawValue
        }
    }

    /// Size of one unit in its family's base unit (m, kg, ml, s, B, px, m², rad). Not used for currency or temperature.
    var baseFactor: Double {
        switch self {
        case .millimeter: 0.001; case .centimeter: 0.01; case .meter: 1; case .kilometer: 1_000
        case .inch: 0.0254; case .foot: 0.3048; case .yard: 0.9144; case .mile: 1_609.344
        case .gram: 0.001; case .kilogram: 1; case .tonne: 1_000; case .ounce: 0.028349523125; case .pound: 0.45359237
        case .milliliter: 1; case .liter: 1_000; case .teaspoon: 4.92892159375; case .tablespoon: 14.78676478125
        case .cup: 236.5882365; case .gallon: 3_785.411784
        // A month is 1/12 of a 365-day year, as in the reference wiki.
        case .second: 1; case .minute: 60; case .hour: 3_600; case .day: 86_400; case .week: 604_800
        case .month: 2_628_000; case .year: 31_536_000
        case .byte: 1; case .kilobyte: 1e3; case .megabyte: 1e6; case .gigabyte: 1e9; case .terabyte: 1e12
        case .pixel: 1; case .point: 96 / 72
        case .squareCentimeter: 0.0001; case .squareMeter: 1; case .squareKilometer: 1e6; case .squareFoot: 0.09290304
        case .hectare: 10_000; case .acre: 4_046.8564224
        case .degree: .pi / 180; case .radian: 1
        default: 1
        }
    }

    static func parse(_ text: String) -> UnitIdentifier? {
        let key = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if let alias = aliases[key] { return alias }
        guard let code = UnitIdentifier(rawValue: key), code.family == .currency else { return nil }
        return code
    }

    // Single letters that would block common variable names (c, f, k, t) are deliberately not aliases.
    private static let aliases: [String: UnitIdentifier] = {
        var table: [String: UnitIdentifier] = [:]
        func add(_ unit: UnitIdentifier, _ names: String...) { names.forEach { table[$0] = unit } }
        add(.usd, "$", "dollar", "dollars"); add(.eur, "€", "euro", "euros"); add(.gbp, "£", "pound sterling")
        add(.jpy, "¥", "yen"); add(.chf, "franc", "francs", "swiss franc", "swiss francs")
        add(.millimeter, "mm", "millimeter", "millimeters", "millimetre", "millimetres")
        add(.centimeter, "cm", "centimeter", "centimeters", "centimetre", "centimetres")
        add(.meter, "m", "meter", "meters", "metre", "metres")
        add(.kilometer, "km", "kilometer", "kilometers", "kilometre", "kilometres")
        add(.inch, "in", "inch", "inches", "\""); add(.foot, "ft", "foot", "feet")
        add(.yard, "yd", "yard", "yards"); add(.mile, "mi", "mile", "miles")
        add(.gram, "g", "gram", "grams"); add(.kilogram, "kg", "kilogram", "kilograms")
        add(.tonne, "tonne", "tonnes", "ton", "tons"); add(.ounce, "oz", "ounce", "ounces")
        add(.pound, "lb", "lbs", "pound", "pounds")
        add(.milliliter, "ml", "milliliter", "milliliters", "millilitre", "millilitres")
        add(.liter, "l", "liter", "liters", "litre", "litres")
        add(.teaspoon, "tsp", "teaspoon", "teaspoons", "tea spoon", "tea spoons")
        add(.tablespoon, "tbsp", "tablespoon", "tablespoons", "table spoon", "table spoons")
        add(.cup, "cup", "cups"); add(.gallon, "gal", "gallon", "gallons")
        add(.second, "s", "sec", "secs", "second", "seconds"); add(.minute, "min", "mins", "minute", "minutes")
        add(.hour, "h", "hr", "hrs", "hour", "hours"); add(.day, "day", "days")
        add(.week, "wk", "week", "weeks"); add(.month, "month", "months"); add(.year, "yr", "yrs", "year", "years")
        add(.byte, "b", "byte", "bytes"); add(.kilobyte, "kb", "kilobyte", "kilobytes")
        add(.megabyte, "mb", "megabyte", "megabytes"); add(.gigabyte, "gb", "gigabyte", "gigabytes")
        add(.terabyte, "tb", "terabyte", "terabytes")
        add(.pixel, "px", "pixel", "pixels"); add(.point, "pt", "point", "points")
        add(.squareCentimeter, "cm2", "cm²", "square centimeter", "square centimeters")
        add(.squareMeter, "m2", "m²", "sqm", "square meter", "square meters", "square metre", "square metres")
        add(.squareKilometer, "km2", "km²", "square kilometer", "square kilometers")
        add(.squareFoot, "ft2", "ft²", "sqft", "square foot", "square feet")
        add(.hectare, "ha", "hectare", "hectares"); add(.acre, "acre", "acres")
        add(.degree, "°", "deg", "degree", "degrees"); add(.radian, "rad", "radian", "radians")
        add(.celsius, "°c", "celsius"); add(.fahrenheit, "°f", "fahrenheit"); add(.kelvin, "kelvin")
        return table
    }()
}
