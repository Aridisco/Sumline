import Foundation

nonisolated struct CalculationValue: Equatable, Sendable {
    var amount: Double
    var unit: UnitIdentifier?
    var date: Date? = nil
    /// `amount` is a fraction (0.1 for 10%); `x - 10%` applies it relative to `x`.
    var isPercent = false
    /// The value went through a currency conversion, so it depends on exchange rates.
    var usedRates = false
    /// Set for clock times: the date is shown as a time in this zone.
    var timeZone: TimeZone? = nil

    static let zero = CalculationValue(amount: 0, unit: nil)
}
