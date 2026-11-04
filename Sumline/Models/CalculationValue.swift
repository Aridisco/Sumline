import Foundation

nonisolated struct CalculationValue: Equatable, Sendable {
    var amount: Double
    /// Any product of units with powers (`EUR/km`, `m²`); empty for a plain number.
    var units: UnitExpression
    var date: Date? = nil
    /// `amount` is a fraction (0.1 for 10%); `x - 10%` applies it relative to `x`.
    var isPercent = false
    /// The value went through a currency conversion, so it depends on exchange rates.
    var usedRates = false
    /// Set for clock times: the date is shown as a time in this zone.
    var timeZone: TimeZone? = nil
    /// How the result is shown (`in hex`, `in sci`); it doesn't change the amount.
    var format: DisplayFormat = .decimal

    init(amount: Double, unit: UnitIdentifier?, date: Date? = nil, isPercent: Bool = false, usedRates: Bool = false, timeZone: TimeZone? = nil) {
        self.init(amount: amount, units: UnitExpression(unit), date: date, isPercent: isPercent, usedRates: usedRates, timeZone: timeZone)
    }

    init(amount: Double, units: UnitExpression, date: Date? = nil, isPercent: Bool = false, usedRates: Bool = false, timeZone: TimeZone? = nil) {
        self.amount = amount
        self.units = units
        self.date = date
        self.isPercent = isPercent
        self.usedRates = usedRates
        self.timeZone = timeZone
    }

    /// The unit when the value has exactly one, to the first power; nil for plain numbers and compound units.
    var unit: UnitIdentifier? {
        get { units.single }
        set { units = UnitExpression(newValue) }
    }

    static let zero = CalculationValue(amount: 0, unit: nil)
}

nonisolated enum DisplayFormat: Sendable {
    case decimal, binary, octal, hexadecimal, scientific
    /// A date shown with its local time (`fromunix 1700000000`).
    case dateTime

    /// The word after `in`: `0o17 in hex`, `5 300 in sci`.
    init?(name: String) {
        switch name.lowercased() {
        case "bin", "binary": self = .binary
        case "oct", "octal": self = .octal
        case "hex", "hexadecimal": self = .hexadecimal
        case "sci", "scientific": self = .scientific
        default: return nil
        }
    }
}
