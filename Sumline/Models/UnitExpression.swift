import Foundation

/// A product of units with integer powers: `EUR/km` is EUR¹·km⁻¹, `m²` is m². A single unit to the first power
/// is the common case and reads exactly like `UnitIdentifier`.
nonisolated struct UnitExpression: Hashable, Sendable {
    struct Term: Hashable, Sendable {
        var unit: UnitIdentifier
        var power: Int
    }

    /// In first-seen order, so `450 km * 0.08 EUR` reads `km·EUR`. Never holds a zero power.
    private(set) var terms: [Term] = []

    static let none = UnitExpression()

    init() {}

    init(_ unit: UnitIdentifier?) {
        if let unit { terms = [Term(unit: unit, power: 1)] }
    }

    var isEmpty: Bool { terms.isEmpty }

    /// The unit when this is exactly one unit to the first power.
    var single: UnitIdentifier? {
        terms.count == 1 && terms[0].power == 1 ? terms[0].unit : nil
    }

    var hasTemperature: Bool { terms.contains { $0.unit.family == .temperature } }

    /// Power per family, with areas counted as length²: two values can be added or converted only if these match.
    var dimension: [UnitFamily: Int] {
        var result: [UnitFamily: Int] = [:]
        for term in expandingAreas().terms { result[term.unit.family, default: 0] += term.power }
        return result.filter { $0.value != 0 }
    }

    /// A currency multiplied by another quantity (`km·EUR`, `h·EUR`): almost always a forgotten "/".
    var isSuspicious: Bool {
        terms.contains { $0.unit.family == .currency && $0.power > 0 }
            && terms.contains { $0.unit.family != .currency && $0.power > 0 }
    }

    func multiplied(by other: UnitExpression) -> UnitExpression {
        var result = self
        for term in other.terms { result.add(term.unit, power: term.power) }
        return result
    }

    func inverted() -> UnitExpression {
        var result = UnitExpression()
        result.terms = terms.map { Term(unit: $0.unit, power: -$0.power) }
        return result
    }

    func raised(to power: Int) -> UnitExpression {
        var result = UnitExpression()
        result.terms = power == 0 ? [] : terms.map { Term(unit: $0.unit, power: $0.power * power) }
        return result
    }

    mutating func add(_ unit: UnitIdentifier, power: Int) {
        if let index = terms.firstIndex(where: { $0.unit == unit }) {
            terms[index].power += power
            if terms[index].power == 0 { terms.remove(at: index) }
        } else if power != 0 {
            terms.append(Term(unit: unit, power: power))
        }
    }

    /// Areas become length² so `m² / m` combines with lengths.
    func expandingAreas() -> UnitExpression { expandingAreasWithFactor().expression }

    /// Also returns the factor to multiply the amount by (1 ha = 10 000 m²).
    func expandingAreasWithFactor() -> (expression: UnitExpression, factor: Double) {
        var result = UnitExpression()
        var factor = 1.0
        for term in terms {
            if let (length, areaFactor) = Self.lengthSquared(for: term.unit) {
                result.add(length, power: 2 * term.power)
                factor *= Foundation.pow(areaFactor, Double(term.power))
            } else {
                result.add(term.unit, power: term.power)
            }
        }
        return (result, factor)
    }

    /// Length² back to an area unit when it is the only length term (`m·m` → `m²`). Returns the factor too.
    func collapsingAreas() -> (expression: UnitExpression, factor: Double) {
        let lengths = terms.filter { $0.unit.family == .length }
        guard lengths.count == 1, lengths[0].power == 2 || lengths[0].power == -2 else { return (self, 1) }
        let length = lengths[0].unit
        let area: UnitIdentifier
        var factor = 1.0
        switch length {
        case .centimeter: area = .squareCentimeter
        case .meter: area = .squareMeter
        case .kilometer: area = .squareKilometer
        case .foot: area = .squareFoot
        default:
            // mm², in², yd², mi² have no area unit of their own: express them in m².
            area = .squareMeter
            factor = Foundation.pow(length.baseFactor, 2)
        }
        let sign = lengths[0].power > 0 ? 1 : -1
        var result = UnitExpression()
        for term in terms {
            if term.unit == length { result.add(area, power: sign) } else { result.add(term.unit, power: term.power) }
        }
        return (result, Foundation.pow(factor, Double(sign)))
    }

    /// `EUR/km`, `km·EUR`, `m²`, `kg/m³`, `/h`.
    var displayName: String {
        if let single { return single.displayName }
        let numerator = terms.filter { $0.power > 0 }.map { Self.name($0.unit, power: $0.power) }
        let denominator = terms.filter { $0.power < 0 }.map { Self.name($0.unit, power: -$0.power) }
        let top = numerator.joined(separator: "·")
        guard denominator.isEmpty == false else { return top }
        let bottom = denominator.count == 1 ? denominator[0] : "(\(denominator.joined(separator: "·")))"
        return "\(top)/\(bottom)"
    }

    /// Parses a conversion target: `km/h`, `USD/mi`, `kg/m3`, `m*s`, and the speed names `mph`, `kph`, `kmh`.
    static func parse(_ text: String) -> UnitExpression? {
        let key = text.trimmingCharacters(in: .whitespaces)
        if let unit = UnitIdentifier.parse(key) { return UnitExpression(unit) }
        switch key.lowercased() {
        case "mph": return UnitExpression(.mile).multiplied(by: UnitExpression(.hour).inverted())
        case "kph", "kmh", "km/h": return UnitExpression(.kilometer).multiplied(by: UnitExpression(.hour).inverted())
        default: break
        }
        let halves = key.split(separator: "/", omittingEmptySubsequences: false)
        guard (1...2).contains(halves.count) else { return nil }
        var result = UnitExpression()
        for (index, half) in halves.enumerated() {
            let sign = index == 0 ? 1 : -1
            let factors = half.split(whereSeparator: { "*·".contains($0) })
            guard factors.isEmpty == false || index == 0 && half.isEmpty else { return nil }
            for factor in factors {
                guard let (unit, power) = parseFactor(String(factor)) else { return nil }
                result.add(unit, power: sign * power)
            }
        }
        return result.isEmpty ? nil : result
    }

    private static func parseFactor(_ text: String) -> (UnitIdentifier, Int)? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if let unit = UnitIdentifier.parse(trimmed) { return (unit, 1) }
        for (suffix, power) in [("²", 2), ("³", 3), ("^2", 2), ("^3", 3), ("2", 2), ("3", 3)] where trimmed.hasSuffix(suffix) {
            if let unit = UnitIdentifier.parse(String(trimmed.dropLast(suffix.count))) { return (unit, power) }
        }
        return nil
    }

    private static func name(_ unit: UnitIdentifier, power: Int) -> String {
        let superscripts: [Character] = ["⁰", "¹", "²", "³", "⁴", "⁵", "⁶", "⁷", "⁸", "⁹"]
        guard power != 1 else { return unit.displayName }
        return unit.displayName + String(String(power).map { superscripts[Int(String($0)) ?? 0] })
    }

    /// The length whose square an area unit is, and the area's size in that length squared.
    private static func lengthSquared(for unit: UnitIdentifier) -> (UnitIdentifier, Double)? {
        switch unit {
        case .squareCentimeter: (.centimeter, 1)
        case .squareMeter: (.meter, 1)
        case .squareKilometer: (.kilometer, 1)
        case .squareFoot: (.foot, 1)
        case .hectare: (.meter, 10_000)
        case .acre: (.meter, 4_046.8564224)
        default: nil
        }
    }
}
