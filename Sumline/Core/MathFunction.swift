import Foundation

nonisolated enum MathFunction: Sendable {
    case sqrt, cbrt, abs, round, ceil, floor, log, ln
    case sin, cos, tan, asin, acos, atan, sinh, cosh, tanh, factorial

    /// One spelling each, for the completion list.
    static let names = ["sqrt", "cbrt", "abs", "round", "ceil", "floor", "log", "ln", "sin", "cos", "tan",
                        "asin", "acos", "atan", "sinh", "cosh", "tanh", "fact"]

    init?(name: String) {
        switch name.lowercased() {
        case "sqrt", "root": self = .sqrt
        case "cbrt": self = .cbrt
        case "abs": self = .abs
        case "round": self = .round
        case "ceil", "ceiling": self = .ceil
        case "floor": self = .floor
        case "log": self = .log
        case "ln": self = .ln
        case "sin": self = .sin
        case "cos": self = .cos
        case "tan": self = .tan
        case "asin", "arcsin": self = .asin
        case "acos", "arccos": self = .acos
        case "atan", "arctan": self = .atan
        case "sinh": self = .sinh
        case "cosh": self = .cosh
        case "tanh": self = .tanh
        case "fact", "factorial": self = .factorial
        default: return nil
        }
    }

    func apply(_ value: CalculationValue) throws -> CalculationValue {
        guard value.date == nil else { throw CalculatorError.incompatibleUnits }
        var result = value
        result.isPercent = false
        switch self {
        case .abs: result.amount = Swift.abs(value.amount)
        case .round: result.amount = value.amount.rounded()
        case .ceil: result.amount = value.amount.rounded(.up)
        case .floor: result.amount = value.amount.rounded(.down)
        case .sin, .cos, .tan:
            // Plain numbers are radians; `sin 30°` / `sin(30 deg)` convert first.
            guard value.units.isEmpty || value.unit?.family == .angle else { throw CalculatorError.incompatibleUnits }
            let radians = value.amount * (value.unit?.baseFactor ?? 1)
            result.unit = nil
            result.amount = self == .sin ? Foundation.sin(radians) : self == .cos ? Foundation.cos(radians) : Foundation.tan(radians)
        default:
            guard value.units.isEmpty else { throw CalculatorError.incompatibleUnits }
            result.amount = try unitless(value.amount)
            if self == .asin || self == .acos || self == .atan { result.unit = .radian }
        }
        guard result.amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return result
    }

    /// `root(3, 27)` = 3. An odd whole degree keeps the sign of a negative radicand: `root(3, -8)` = -2.
    static func root(degree: CalculationValue, of radicand: CalculationValue) throws -> CalculationValue {
        guard degree.units.isEmpty, radicand.units.isEmpty, degree.date == nil, radicand.date == nil else { throw CalculatorError.incompatibleUnits }
        let n = degree.amount, x = radicand.amount
        guard n != 0 else { throw CalculatorError.nonFiniteResult }
        let isOddWhole = n == n.rounded() && Int(exactly: n).map { $0 % 2 != 0 } == true
        let amount = x < 0 && isOddWhole ? -Foundation.pow(-x, 1 / n) : Foundation.pow(x, 1 / n)
        guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return CalculationValue(amount: amount, unit: nil)
    }

    private func unitless(_ x: Double) throws -> Double {
        switch self {
        case .sqrt: return Foundation.sqrt(x)
        case .cbrt: return Foundation.cbrt(x)
        case .log: return Foundation.log10(x)
        case .ln: return Foundation.log(x)
        case .asin: return Foundation.asin(x)
        case .acos: return Foundation.acos(x)
        case .atan: return Foundation.atan(x)
        case .sinh: return Foundation.sinh(x)
        case .cosh: return Foundation.cosh(x)
        case .tanh: return Foundation.tanh(x)
        case .factorial:
            // 170! is the largest factorial a Double can hold.
            guard x >= 0, x <= 170, x.rounded() == x else { throw CalculatorError.nonFiniteResult }
            return (1...max(1, Int(x))).reduce(1.0) { $0 * Double($1) }
        default: return x
        }
    }
}
