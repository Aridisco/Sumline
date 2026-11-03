import Foundation

nonisolated struct ExpressionParser {
    private let tokens: [Token]
    private let variables: [String: CalculationValue]
    private let converter: UnitConverter
    private var index = 0

    init(expression: String, variables: [String: CalculationValue], converter: UnitConverter = UnitConverter()) {
        tokens = Tokenizer.tokenize(expression)
        self.variables = variables
        self.converter = converter
    }

    mutating func parse() throws -> CalculationValue {
        let value = try parseAddition()
        guard current == .end else { throw CalculatorError.invalidExpression }
        guard value.amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return value
    }

    private var current: Token { tokens[min(index, tokens.count - 1)] }

    private mutating func advance() {
        index += 1
    }

    private mutating func parseAddition() throws -> CalculationValue {
        var value = try parseMultiplication()
        while current == .plus || current == .minus {
            let operation = current
            advance()
            let next = try parseMultiplication()
            value = try combine(value, next, operation: operation)
        }
        return value
    }

    private mutating func parseMultiplication() throws -> CalculationValue {
        var value = try parseUnary()
        while current == .multiply || current == .divide || current == .modulo {
            let operation = current
            advance()
            let next = try parseUnary()
            value = try combine(value, next, operation: operation)
        }
        return value
    }

    // Unary minus binds looser than ^, so -2^2 = -(2^2).
    private mutating func parseUnary() throws -> CalculationValue {
        guard current == .minus else { return try parsePower() }
        advance()
        var value = try parseUnary()
        value.amount *= -1
        return value
    }

    private mutating func parsePower() throws -> CalculationValue {
        var value = try parsePrimary()
        guard current == .power else { return value }
        advance()
        // Right-associative: 2^3^2 = 2^(3^2); also allows 2^-1.
        let exponent = try parseUnary()
        guard exponent.unit == nil, value.date == nil, exponent.date == nil else { throw CalculatorError.incompatibleUnits }
        value.amount = Foundation.pow(value.amount, exponent.amount)
        value.isPercent = false
        guard value.amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return value
    }

    private mutating func parsePrimary() throws -> CalculationValue {
        switch current {
        case let .number(amount):
            advance()
            var value = CalculationValue(amount: amount, unit: nil)
            if case let .identifier(word) = current, let scale = Self.scale(for: word) {
                value.amount *= scale
                advance()
            }
            if current == .percent {
                advance()
                value.amount /= 100
                value.isPercent = true
            } else if case let .identifier(name) = current, let unit = UnitIdentifier.parse(name) {
                value.unit = unit
                advance()
            }
            return value
        case .dollar:
            advance()
            guard case let .number(amount) = current else { throw CalculatorError.invalidExpression }
            advance()
            return CalculationValue(amount: amount, unit: .usd)
        case .euro:
            advance()
            guard case let .number(amount) = current else { throw CalculatorError.invalidExpression }
            advance()
            return CalculationValue(amount: amount, unit: .eur)
        case .pound:
            advance()
            guard case let .number(amount) = current else { throw CalculatorError.invalidExpression }
            advance()
            return CalculationValue(amount: amount, unit: .gbp)
        case let .identifier(name):
            advance()
            if let function = MathFunction(name: name) {
                // `sqrt(16)` or `sqrt 16`; without parentheses the argument binds like a power operand.
                guard current == .leftParenthesis else { return try function.apply(parsePower()) }
                advance()
                let argument = try parseAddition()
                guard current == .rightParenthesis else { throw unclosedParenthesisError }
                advance()
                return try function.apply(argument)
            }
            if name.lowercased() == "pi" { return CalculationValue(amount: .pi, unit: nil) }
            if name.lowercased() == "e" { return CalculationValue(amount: Foundation.exp(1), unit: nil) }
            guard let value = variables[name.lowercased()] else { throw CalculatorError.unknownVariable(name) }
            return value
        case .leftParenthesis:
            advance()
            let value = try parseAddition()
            guard current == .rightParenthesis else { throw unclosedParenthesisError }
            advance()
            return value
        default:
            // `5 +`: the line ends right after an operator.
            if current == .end, index > 0, let symbol = Self.symbol(of: tokens[index - 1]) {
                throw CalculatorError.missingOperand(symbol)
            }
            throw CalculatorError.invalidExpression
        }
    }

    private var unclosedParenthesisError: CalculatorError {
        current == .end ? .missingParenthesis : .invalidExpression
    }

    private static func symbol(of token: Token) -> String? {
        switch token {
        case .plus: "+"
        case .minus: "-"
        case .multiply: "*"
        case .divide: "/"
        case .modulo: "mod"
        case .power: "^"
        default: nil
        }
    }

    /// Case matters for single letters: `M` is a million, `m` is metres.
    private static func scale(for word: String) -> Double? {
        switch word {
        case "k", "K": return 1e3
        case "M": return 1e6
        default: break
        }
        switch word.lowercased() {
        case "thousand": return 1e3
        case "million": return 1e6
        case "billion", "bn": return 1e9
        case "trillion": return 1e12
        default: return nil
        }
    }

    private func combine(_ lhs: CalculationValue, _ rhs: CalculationValue, operation: Token) throws -> CalculationValue {
        // shortcut: date arithmetic is limited to the relative-date forms in CalculatorEngine; upgrade with a Duration value type.
        guard lhs.date == nil, rhs.date == nil else { throw CalculatorError.incompatibleUnits }
        if operation == .plus || operation == .minus, rhs.isPercent, lhs.isPercent == false {
            let factor = operation == .plus ? 1 + rhs.amount : 1 - rhs.amount
            let amount = lhs.amount * factor
            guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
            return CalculationValue(amount: amount, unit: lhs.unit, usedRates: lhs.usedRates)
        }
        switch operation {
        case .plus, .minus:
            let normalizedRight = try converter.normalized(rhs, to: lhs.unit)
            let amount = operation == .plus ? lhs.amount + normalizedRight.amount : lhs.amount - normalizedRight.amount
            return CalculationValue(amount: amount, unit: lhs.unit ?? rhs.unit, isPercent: lhs.isPercent && rhs.isPercent,
                                    usedRates: lhs.usedRates || normalizedRight.usedRates)
        case .multiply:
            guard lhs.unit == nil || rhs.unit == nil else { throw CalculatorError.incompatibleUnits }
            let amount = lhs.amount * rhs.amount
            guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
            return CalculationValue(amount: amount, unit: lhs.unit ?? rhs.unit, usedRates: lhs.usedRates || rhs.usedRates)
        case .divide:
            guard lhs.unit == nil || rhs.unit == nil else { throw CalculatorError.incompatibleUnits }
            guard rhs.amount != 0 else { throw CalculatorError.divisionByZero }
            let amount = lhs.amount / rhs.amount
            guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
            return CalculationValue(amount: amount, unit: lhs.unit, usedRates: lhs.usedRates || rhs.usedRates)
        case .modulo:
            guard rhs.unit == nil else { throw CalculatorError.incompatibleUnits }
            guard rhs.amount != 0 else { throw CalculatorError.divisionByZero }
            return CalculationValue(amount: lhs.amount.truncatingRemainder(dividingBy: rhs.amount), unit: lhs.unit, usedRates: lhs.usedRates)
        default:
            throw CalculatorError.invalidExpression
        }
    }
}

nonisolated enum Token: Equatable {
    case number(Double)
    case identifier(String)
    case invalid(String)
    case plus, minus, multiply, divide, modulo, power, percent
    case leftParenthesis, rightParenthesis, dollar, euro, pound, end
}
