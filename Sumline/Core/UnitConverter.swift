import Foundation

nonisolated struct UnitConverter: Sendable {
    var rates: CurrencyRates = .builtIn
    /// Size of one CSS `em` in pixels, and the screen density used for px ↔ cm/in (Settings).
    var emPixels: Double = 16
    var ppi: Double = 96

    func converted(_ value: CalculationValue, to destination: UnitIdentifier) throws -> CalculationValue {
        guard value.units.isEmpty == false else { return CalculationValue(amount: value.amount, unit: destination, usedRates: value.usedRates) }
        guard let source = value.unit else { return try converted(value, to: UnitExpression(destination)) }
        let screenAndLength = Set([source.family, destination.family]) == [.screen, .length]
        guard source.family == destination.family || screenAndLength else { throw CalculatorError.incompatibleUnits }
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
            amount = value.amount * (try physicalScale(source, screenAndLength)) / (try physicalScale(destination, screenAndLength))
        }
        guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return CalculationValue(amount: amount, unit: destination, usedRates: value.usedRates || source.family == .currency)
    }

    /// Any unit expression of the same dimension: `km/h` → `mph`, `EUR/km` → `USD/mi`, `m²` → `ha`.
    func converted(_ value: CalculationValue, to destination: UnitExpression) throws -> CalculationValue {
        if let single = destination.single, value.units.isEmpty || value.unit != nil { return try converted(value, to: single) }
        guard value.units.isEmpty == false else { return CalculationValue(amount: value.amount, units: destination, usedRates: value.usedRates) }
        // Temperatures have an offset zero, so they only convert one-to-one (above), never inside a compound unit.
        guard value.units.hasTemperature == false, destination.hasTemperature == false,
              value.units.dimension == destination.dimension else { throw CalculatorError.incompatibleUnits }
        let source = value.units.expandingAreasWithFactor()
        let target = destination.expandingAreasWithFactor()
        var amount = value.amount * source.factor / target.factor
        var usedRates = value.usedRates
        for term in source.expression.terms {
            amount *= try Foundation.pow(baseScale(term.unit), Double(term.power))
            usedRates = usedRates || term.unit.family == .currency
        }
        for term in target.expression.terms {
            amount /= try Foundation.pow(baseScale(term.unit), Double(term.power))
            usedRates = usedRates || term.unit.family == .currency
        }
        guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return CalculationValue(amount: amount, units: destination, usedRates: usedRates)
    }

    /// For `+`/`-` and sums: a plain number joins any unit; otherwise the value converts to `units`.
    func normalized(_ value: CalculationValue, to units: UnitExpression) throws -> CalculationValue {
        guard units.isEmpty == false, value.units.isEmpty == false else { return value }
        return try converted(value, to: units)
    }

    /// Re-expresses `value` in the units `reference` already uses for the same families, so in
    /// `0.08 EUR/km * 3 mi` the miles become kilometres and cancel. Areas come back as length².
    func aligned(_ value: CalculationValue, to reference: UnitExpression) throws -> CalculationValue {
        let referenceTerms = reference.expandingAreas().terms
        let expanded = value.units.expandingAreasWithFactor()
        var amount = value.amount * expanded.factor
        var units = UnitExpression()
        var usedRates = value.usedRates
        for term in expanded.expression.terms {
            if term.unit.family != .temperature,
               let target = referenceTerms.first(where: { $0.unit.family == term.unit.family })?.unit, target != term.unit {
                amount *= try Foundation.pow(baseScale(term.unit) / baseScale(target), Double(term.power))
                usedRates = usedRates || term.unit.family == .currency
                units.add(target, power: term.power)
            } else {
                units.add(term.unit, power: term.power)
            }
        }
        guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return CalculationValue(amount: amount, units: units, isPercent: value.isPercent, usedRates: usedRates)
    }

    /// Screen units in metres through the screen density (one px is 1/ppi inch) when converting to a length.
    // shortcut: only single-unit conversions cross screen ↔ length; px/s → cm/s would need it in `dimension` too.
    private func physicalScale(_ unit: UnitIdentifier, _ screenAndLength: Bool) throws -> Double {
        let scale = try baseScale(unit)
        return screenAndLength && unit.family == .screen ? scale * 0.0254 / ppi : scale
    }

    /// Size of one unit in its family's base unit; currencies in euros.
    private func baseScale(_ unit: UnitIdentifier) throws -> Double {
        if unit == .em { return emPixels }
        guard unit.family == .currency else { return unit.baseFactor }
        guard let euros = rates.euroValue(of: unit.rawValue) else { throw CalculatorError.missingRate(unit.displayName) }
        return euros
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
