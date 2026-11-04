import Foundation

nonisolated enum UnitFamily: Sendable {
    case currency, length, mass, volume, duration, data, screen, area, angle, temperature
}

nonisolated enum UnitIdentifier: String, CaseIterable, Codable, Sendable {
    // Currencies: rawValue is the ISO 4217 code, converted through `CurrencyRates`.
    case usd, eur, gbp, jpy, chf, cad, aud, cny, sek, nok, dkk, pln, czk, huf, inr, brl, mxn, hkd, sgd, krw, nzd, zar
    case bgn, ron, isk, `try`, ils, idr, myr, php, thb
    // Crypto: priced in EUR by CoinGecko, so they convert like any currency.
    case btc, eth, usdt, bnb, xrp, sol, ada, doge, ltc, usdc
    case millimeter, centimeter, meter, kilometer, inch, foot, yard, mile
    case nanometer, micrometer, megameter, gigameter, terameter
    case gram, kilogram, tonne, ounce, pound
    case nanogram, microgram, milligram, megagram, gigagram, teragram
    case milliliter, liter, teaspoon, tablespoon, cup, gallon, pint, fluidOunce
    case nanoliter, microliter, kiloliter, megaliter, gigaliter, teraliter
    case second, minute, hour, day, week, month, year
    case nanosecond, microsecond, millisecond, kilosecond, megasecond, gigasecond, terasecond
    case byte, kilobyte, megabyte, gigabyte, terabyte
    case bit, kilobit, megabit, gigabit, terabit, kibibyte, mebibyte, gibibyte, tebibyte
    /// `em` is a number of pixels set in Settings, so `UnitConverter` sizes it, not `baseFactor`.
    case pixel, point, em
    case squareCentimeter, squareMeter, squareKilometer, squareFoot, hectare, acre
    case degree, radian
    case celsius, fahrenheit, kelvin

    var family: UnitFamily {
        switch self {
        case .usd, .eur, .gbp, .jpy, .chf, .cad, .aud, .cny, .sek, .nok, .dkk, .pln, .czk, .huf, .inr, .brl, .mxn, .hkd, .sgd, .krw, .nzd, .zar,
             .bgn, .ron, .isk, .`try`, .ils, .idr, .myr, .php, .thb,
             .btc, .eth, .usdt, .bnb, .xrp, .sol, .ada, .doge, .ltc, .usdc: .currency
        case .millimeter, .centimeter, .meter, .kilometer, .inch, .foot, .yard, .mile,
             .nanometer, .micrometer, .megameter, .gigameter, .terameter: .length
        case .gram, .kilogram, .tonne, .ounce, .pound, .nanogram, .microgram, .milligram, .megagram, .gigagram, .teragram: .mass
        case .milliliter, .liter, .teaspoon, .tablespoon, .cup, .gallon, .pint, .fluidOunce,
             .nanoliter, .microliter, .kiloliter, .megaliter, .gigaliter, .teraliter: .volume
        case .second, .minute, .hour, .day, .week, .month, .year,
             .nanosecond, .microsecond, .millisecond, .kilosecond, .megasecond, .gigasecond, .terasecond: .duration
        case .byte, .kilobyte, .megabyte, .gigabyte, .terabyte,
             .bit, .kilobit, .megabit, .gigabit, .terabit, .kibibyte, .mebibyte, .gibibyte, .tebibyte: .data
        case .pixel, .point, .em: .screen
        case .squareCentimeter, .squareMeter, .squareKilometer, .squareFoot, .hectare, .acre: .area
        case .degree, .radian: .angle
        case .celsius, .fahrenheit, .kelvin: .temperature
        }
    }

    var displayName: String {
        if let prefixed = Self.prefixed[self] { return prefixed.symbol }
        return switch self {
        case _ where family == .currency: rawValue.uppercased()
        case .millimeter: "mm"; case .centimeter: "cm"; case .meter: "m"; case .kilometer: "km"
        case .inch: "in"; case .foot: "ft"; case .yard: "yd"; case .mile: "mi"
        case .gram: "g"; case .kilogram: "kg"; case .tonne: "t"; case .ounce: "oz"; case .pound: "lb"
        case .milliliter: "ml"; case .liter: "L"; case .teaspoon: "tsp"; case .tablespoon: "tbsp"; case .cup: "cups"; case .gallon: "gal"
        case .second: "s"; case .minute: "min"; case .hour: "h"; case .day: "days"; case .week: "weeks"; case .month: "months"; case .year: "years"
        case .byte: "B"; case .kilobyte: "KB"; case .megabyte: "MB"; case .gigabyte: "GB"; case .terabyte: "TB"
        case .pint: "pint"; case .fluidOunce: "fl oz"
        case .pixel: "px"; case .point: "pt"
        case .squareCentimeter: "cm²"; case .squareMeter: "m²"; case .squareKilometer: "km²"; case .squareFoot: "ft²"; case .hectare: "ha"; case .acre: "ac"
        case .degree: "°"; case .radian: "rad"
        case .celsius: "°C"; case .fahrenheit: "°F"; case .kelvin: "K"
        default: rawValue
        }
    }

    /// Size of one unit in its family's base unit (m, kg, ml, s, B, px, m², rad). Not used for currency or temperature.
    var baseFactor: Double {
        if let prefixed = Self.prefixed[self] { return prefixed.factor }
        return switch self {
        case .millimeter: 0.001; case .centimeter: 0.01; case .meter: 1; case .kilometer: 1_000
        case .inch: 0.0254; case .foot: 0.3048; case .yard: 0.9144; case .mile: 1_609.344
        case .gram: 0.001; case .kilogram: 1; case .tonne: 1_000; case .ounce: 0.028349523125; case .pound: 0.45359237
        case .milliliter: 1; case .liter: 1_000; case .teaspoon: 4.92892159375; case .tablespoon: 14.78676478125
        case .cup: 236.5882365; case .gallon: 3_785.411784; case .pint: 473.176473; case .fluidOunce: 29.5735295625
        // A month is 1/12 of a 365-day year, as in the reference wiki.
        case .second: 1; case .minute: 60; case .hour: 3_600; case .day: 86_400; case .week: 604_800
        case .month: 2_628_000; case .year: 31_536_000
        case .byte: 1; case .kilobyte: 1e3; case .megabyte: 1e6; case .gigabyte: 1e9; case .terabyte: 1e12
        case .pixel: 1; case .point: 96 / 72
        case .squareCentimeter: 0.0001; case .squareMeter: 1; case .squareKilometer: 1e6; case .squareFoot: 0.09290304
        case .hectare: 10_000; case .acre: 4_046.8564224
        case .degree: Double.pi / 180; case .radian: 1
        default: 1
        }
    }

    var isCrypto: Bool { CurrencyRates.cryptoIDs[rawValue] != nil }

    static func parse(_ text: String) -> UnitIdentifier? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let symbol = symbols[trimmed] { return symbol }
        let key = trimmed.lowercased()
        if let alias = aliases[key] { return alias }
        guard let code = UnitIdentifier(rawValue: key), code.family == .currency else { return nil }
        return code
    }

    /// SI-prefixed units and binary bytes: display symbol and size in the family's base unit (m, kg, ml, s, B).
    private static let prefixed: [UnitIdentifier: (symbol: String, factor: Double)] = [
        .nanometer: ("nm", 1e-9), .micrometer: ("µm", 1e-6), .megameter: ("Mm", 1e6), .gigameter: ("Gm", 1e9), .terameter: ("Tm", 1e12),
        .nanogram: ("ng", 1e-12), .microgram: ("µg", 1e-9), .milligram: ("mg", 1e-6),
        .megagram: ("Mg", 1e3), .gigagram: ("Gg", 1e6), .teragram: ("Tg", 1e9),
        .nanoliter: ("nL", 1e-6), .microliter: ("µL", 1e-3), .kiloliter: ("kL", 1e6),
        .megaliter: ("ML", 1e9), .gigaliter: ("GL", 1e12), .teraliter: ("TL", 1e15),
        .nanosecond: ("ns", 1e-9), .microsecond: ("µs", 1e-6), .millisecond: ("ms", 1e-3), .kilosecond: ("ks", 1e3),
        .megasecond: ("Ms", 1e6), .gigasecond: ("Gs", 1e9), .terasecond: ("Ts", 1e12),
        .bit: ("bit", 0.125), .kilobit: ("kbit", 125), .megabit: ("Mbit", 1.25e5), .gigabit: ("Gbit", 1.25e8), .terabit: ("Tbit", 1.25e11),
        .kibibyte: ("KiB", 1_024), .mebibyte: ("MiB", 1_048_576), .gibibyte: ("GiB", 1_073_741_824), .tebibyte: ("TiB", 1_099_511_627_776)
    ]

    /// Case-sensitive symbols, checked before the case-insensitive aliases: `Mm` is megametres but `mm` millimetres,
    /// `ms` milliseconds but `Ms` megaseconds. A prefix only counts in front of a known unit, so `2M` stays a million.
    private static let symbols: [String: UnitIdentifier] = {
        var table: [String: UnitIdentifier] = [:]
        for (unit, entry) in prefixed {
            table[entry.symbol] = unit
            table[entry.symbol.replacingOccurrences(of: "µ", with: "μ")] = unit // Greek mu, as typed on most keyboards
            if unit.family == .volume { table[entry.symbol.replacingOccurrences(of: "L", with: "l")] = unit }
        }
        table["mL"] = .milliliter
        // b is a bit and B a byte; the prefix letter's case doesn't matter (mb = Mb: a millibit is never meant).
        let data: [(String, UnitIdentifier, UnitIdentifier)] = [("k", .kilobit, .kilobyte), ("m", .megabit, .megabyte),
                                                                ("g", .gigabit, .gigabyte), ("t", .terabit, .terabyte)]
        for (prefix, bit, byte) in data {
            for letter in [prefix, prefix.uppercased()] {
                table[letter + "b"] = bit
                table[letter + "bit"] = bit
                table[letter + "B"] = byte
            }
        }
        table["b"] = .bit
        table["B"] = .byte
        return table
    }()

    // Single letters that would block common variable names (c, f, k, t) are deliberately not aliases.
    private static let aliases: [String: UnitIdentifier] = {
        var table: [String: UnitIdentifier] = [:]
        func add(_ unit: UnitIdentifier, _ names: String...) { names.forEach { table[$0] = unit } }
        add(.usd, "$", "dollar", "dollars"); add(.eur, "€", "euro", "euros"); add(.gbp, "£", "pound sterling", "sterling")
        add(.jpy, "¥", "yen"); add(.chf, "franc", "francs", "swiss franc", "swiss francs")
        add(.cny, "yuan", "renminbi"); add(.inr, "₹", "rupee", "rupees"); add(.krw, "₩", "won"); add(.`try`, "₺", "lira", "liras")
        add(.ils, "₪", "shekel", "shekels"); add(.thb, "฿", "baht"); add(.php, "₱"); add(.pln, "zł", "zloty", "zlotys")
        add(.huf, "forint", "forints"); add(.czk, "koruna"); add(.ron, "leu", "lei"); add(.bgn, "lev", "leva")
        add(.myr, "ringgit"); add(.idr, "rupiah"); add(.zar, "rand")
        add(.btc, "₿", "bitcoin", "bitcoins"); add(.eth, "ether", "ethereum"); add(.usdt, "tether"); add(.xrp, "ripple")
        add(.sol, "solana"); add(.ada, "cardano"); add(.doge, "dogecoin"); add(.ltc, "litecoin")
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
        add(.pint, "pint", "pints"); add(.fluidOunce, "fl oz", "floz", "fluid ounce", "fluid ounces")
        add(.second, "s", "sec", "secs", "second", "seconds"); add(.minute, "min", "mins", "minute", "minutes")
        add(.hour, "h", "hr", "hrs", "hour", "hours"); add(.day, "day", "days")
        add(.week, "wk", "week", "weeks"); add(.month, "month", "months"); add(.year, "yr", "yrs", "year", "years")
        add(.byte, "byte", "bytes"); add(.kilobyte, "kilobyte", "kilobytes")
        add(.megabyte, "megabyte", "megabytes"); add(.gigabyte, "gigabyte", "gigabytes")
        add(.terabyte, "terabyte", "terabytes")
        // nanometer(s), nanometre(s), kibibyte(s), …: the case name is the word.
        for unit in prefixed.keys {
            for word in Set([unit.rawValue, unit.rawValue.replacingOccurrences(of: "meter", with: "metre")
                                                       .replacingOccurrences(of: "liter", with: "litre")]) {
                add(unit, word, word + "s")
            }
        }
        add(.pixel, "px", "pixel", "pixels"); add(.point, "pt", "point", "points"); add(.em, "em", "ems")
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
