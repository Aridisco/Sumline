import Foundation

nonisolated struct UnitConverter: Sendable {
    var rates: CurrencyRates = .builtIn

    func converted(_ value: CalculationValue, to destination: UnitIdentifier) throws -> CalculationValue {
        guard let source = value.unit else { return CalculationValue(amount: value.amount, unit: destination, usedRates: value.usedRates) }
        guard source.family == destination.family else { throw CalculatorError.incompatibleUnits }
        guard source != destination else { return value }
        let amount: Double
        switch source.family {
        case .temperature:
            amount = fromKelvin(toKelvin(value.amount, from: source), to: destination)
        case .currency:
            guard let sourceEuro = rates.euroValue(of: source.rawValue),
                  let destinationEuro = rates.euroValue(of: destination.rawValue) else {
                throw CalculatorError.missingRate(rates.euroValue(of: source.rawValue) == nil ? source.displayName : destination.displayName)
            }
            amount = value.amount * sourceEuro / destinationEuro
        default:
            amount = value.amount * source.baseFactor / destination.baseFactor
        }
        guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return CalculationValue(amount: amount, unit: destination, usedRates: value.usedRates || source.family == .currency)
    }

    func normalized(_ value: CalculationValue, to unit: UnitIdentifier?) throws -> CalculationValue {
        guard let unit else { return value }
        return try converted(value, to: unit)
    }

    private func toKelvin(_ amount: Double, from unit: UnitIdentifier) -> Double {
        switch unit {
        case .celsius: amount + 273.15
        case .fahrenheit: (amount - 32) * 5 / 9 + 273.15
        default: amount
        }
    }

    private func fromKelvin(_ kelvin: Double, to unit: UnitIdentifier) -> Double {
        switch unit {
        case .celsius: kelvin - 273.15
        case .fahrenheit: (kelvin - 273.15) * 9 / 5 + 32
        default: kelvin
        }
    }
}
