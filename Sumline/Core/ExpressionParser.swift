import Foundation

nonisolated struct ExpressionParser {
    private let tokens: [Token]
    private let variables: [String: CalculationValue]
    private let converter: UnitConverter
    private let functions: [String: UserFunction]
    /// Functions being evaluated, so `f(x) = f(x)` (or two that call each other) fails instead of looping.
    private let callStack: Set<String>
    private var index = 0
    /// A unit written alone (`km` in `0.08 EUR/km`) counts as 1 of that unit, but only right after `*` or `/`,
    /// so prose like "pounds of flour" stays text.
    private var bareUnitAllowed = false
    /// Recursion depth, counted in `parseUnary` and `parsePrimary`, so a pasted line with thousands of `(`, `-` or `^`
    /// fails with an error instead of overflowing the stack. Each level of parentheses takes two steps.
    private var depth: Int
    static let maximumDepth = 64

    init(expression: String, variables: [String: CalculationValue], converter: UnitConverter = UnitConverter(),
         functions: [String: UserFunction] = [:], callStack: Set<String> = [], depth: Int = 0) {
        tokens = Tokenizer.tokenize(expression)
        self.variables = variables
        self.converter = converter
        self.functions = functions
        self.callStack = callStack
        self.depth = depth
    }

    mutating func parse() throws -> CalculationValue {
        let value = try parseExpression()
        guard current == .end else { throw CalculatorError.invalidExpression }
        guard value.amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return value
    }

    private var current: Token { tokens[min(index, tokens.count - 1)] }

    private mutating func advance() {
        index += 1
    }

    /// Bitwise operators bind looser than `+ -`, loosest last, as in C: shifts, `&`, `xor`, `|`.
    private static let bitwiseLevels: [[Token]] = [[.bitOr], [.bitXor], [.bitAnd], [.shiftLeft, .shiftRight]]

    private mutating func parseExpression(level: Int = 0) throws -> CalculationValue {
        guard level < Self.bitwiseLevels.count else { return try parseAddition() }
        var value = try parseExpression(level: level + 1)
        while Self.bitwiseLevels[level].contains(current) {
            let operation = current
            advance()
            value = try Self.bitwise(value, try parseExpression(level: level + 1), operation: operation)
        }
        return value
    }

    /// Whole numbers that fit in 64 bits, as signed integers.
    private static func bitwise(_ lhs: CalculationValue, _ rhs: CalculationValue, operation: Token) throws -> CalculationValue {
        func integer(_ value: CalculationValue) throws -> Int64 {
            guard value.units.isEmpty, value.date == nil, value.isPercent == false,
                  value.amount == value.amount.rounded() else { throw CalculatorError.bitwiseNeedsWholeNumbers }
            guard let integer = Int64(exactly: value.amount) else { throw CalculatorError.bitwiseOverflow }
            return integer
        }
        let a = try integer(lhs), b = try integer(rhs)
        let result: Int64
        switch operation {
        case .bitAnd: result = a & b
        case .bitOr: result = a | b
        case .bitXor: result = a ^ b
        case .shiftLeft, .shiftRight:
            guard (0..<64).contains(b) else { throw CalculatorError.bitwiseOverflow }
            if operation == .shiftRight {
                result = a >> b
            } else {
                result = a << b
                guard result >> b == a else { throw CalculatorError.bitwiseOverflow }
            }
        default: throw CalculatorError.invalidExpression
        }
        return CalculationValue(amount: Double(result), unit: nil)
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
            bareUnitAllowed = true
            let next = try parseUnary()
            bareUnitAllowed = false
            value = try combine(value, next, operation: operation)
        }
        return value
    }

    // Unary minus binds looser than ^, so -2^2 = -(2^2).
    private mutating func parseUnary() throws -> CalculationValue {
        try enterNesting()
        defer { depth -= 1 }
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
        guard exponent.units.isEmpty, value.date == nil, exponent.date == nil else { throw CalculatorError.incompatibleUnits }
        if value.units.isEmpty {
            value.amount = Foundation.pow(value.amount, exponent.amount)
        } else {
            // (3 m)^2 = 9 m²: whole powers only, and never of a temperature.
            guard exponent.amount == exponent.amount.rounded(), Swift.abs(exponent.amount) <= 6,
                  value.units.hasTemperature == false else { throw CalculatorError.incompatibleUnits }
            let expanded = value.units.expandingAreasWithFactor()
            let collapsed = expanded.expression.raised(to: Int(exponent.amount)).collapsingAreas()
            value.amount = Foundation.pow(value.amount * expanded.factor, exponent.amount) * collapsed.factor
            value.units = collapsed.expression
        }
        value.isPercent = false
        guard value.amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return value
    }

    private mutating func parsePrimary() throws -> CalculationValue {
        try enterNesting()
        defer { depth -= 1 }
        let allowsBareUnit = bareUnitAllowed
        bareUnitAllowed = false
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
            } else if case let .currency(unit) = current {
                // `5 €`, `100¥`
                value.unit = unit
                advance()
            } else if case let .identifier(first) = current, case let .identifier(second) = tokens[min(index + 1, tokens.count - 1)],
                      let unit = UnitIdentifier.parse("\(first) \(second)") {
                // Two-word units: `5 fl oz`, `3 square meters`.
                value.unit = unit
                advance()
                advance()
            } else if case let .identifier(name) = current, let unit = UnitIdentifier.parse(name) {
                value.unit = unit
                advance()
            }
            return value
        case let .currency(unit):
            advance()
            guard case let .number(amount) = current else { throw CalculatorError.invalidExpression }
            advance()
            return CalculationValue(amount: amount, unit: unit)
        case let .identifier(name):
            advance()
            if name.lowercased() == "fromunix" {
                let seconds = try parsePower()
                guard seconds.units.isEmpty, seconds.date == nil else { throw CalculatorError.incompatibleUnits }
                var value = CalculationValue(amount: seconds.amount, unit: nil, date: Date(timeIntervalSince1970: seconds.amount))
                value.format = .dateTime
                return value
            }
            if let function = functions[name.lowercased()], current == .leftParenthesis {
                advance()
                var arguments = [try parseExpression()]
                while current == .comma {
                    advance()
                    arguments.append(try parseExpression())
                }
                guard current == .rightParenthesis else { throw unclosedParenthesisError }
                advance()
                return try call(name, function, with: arguments)
            }
            if let function = MathFunction(name: name) {
                // `sqrt(16)` or `sqrt 16`; without parentheses the argument binds like a power operand.
                guard current == .leftParenthesis else { return try function.apply(parsePower()) }
                advance()
                let argument = try parseExpression()
                // `root(3, 27)`: the only two-argument form, degree first.
                if current == .comma, name.lowercased() == "root" {
                    advance()
                    let radicand = try parseExpression()
                    guard current == .rightParenthesis else { throw unclosedParenthesisError }
                    advance()
                    return try MathFunction.root(degree: argument, of: radicand)
                }
                guard current == .rightParenthesis else { throw unclosedParenthesisError }
                advance()
                return try function.apply(argument)
            }
            if name.lowercased() == "pi" { return CalculationValue(amount: .pi, unit: nil) }
            if name.lowercased() == "e" { return CalculationValue(amount: Foundation.exp(1), unit: nil) }
            if let value = variables[name.lowercased()] { return value }
            if allowsBareUnit, let unit = UnitIdentifier.parse(name) { return CalculationValue(amount: 1, unit: unit) }
            throw CalculatorError.unknownVariable(name)
        case .leftParenthesis:
            advance()
            let value = try parseExpression()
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

    /// The body sees the note's variables, with the parameters on top.
    private func call(_ name: String, _ function: UserFunction, with arguments: [CalculationValue]) throws -> CalculationValue {
        let key = name.lowercased()
        guard callStack.contains(key) == false else { throw CalculatorError.recursiveFunction(name) }
        guard arguments.count == function.parameters.count else {
            throw CalculatorError.wrongArgumentCount(name: name, expected: function.parameters.count)
        }
        var scope = variables
        for (parameter, argument) in zip(function.parameters, arguments) { scope[parameter] = argument }
        var parser = ExpressionParser(expression: function.body, variables: scope, converter: converter, functions: functions, callStack: callStack.union([key]), depth: depth)
        return try parser.parse()
    }

    /// Callers undo the step with `defer { depth -= 1 }`.
    private mutating func enterNesting() throws {
        depth += 1
        guard depth <= Self.maximumDepth else {
            depth -= 1
            throw CalculatorError.nestedTooDeeply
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
        case .bitAnd: "&"
        case .bitOr: "|"
        case .bitXor: "xor"
        case .shiftLeft: "<<"
        case .shiftRight: ">>"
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
            return CalculationValue(amount: amount, units: lhs.units, usedRates: lhs.usedRates)
        }
        switch operation {
        case .plus, .minus:
            let normalizedRight = try converter.normalized(rhs, to: lhs.units)
            let amount = operation == .plus ? lhs.amount + normalizedRight.amount : lhs.amount - normalizedRight.amount
            return CalculationValue(amount: amount, units: lhs.units.isEmpty ? rhs.units : lhs.units, isPercent: lhs.isPercent && rhs.isPercent,
                                    usedRates: lhs.usedRates || normalizedRight.usedRates)
        case .multiply, .divide:
            // Units multiply like numbers: km × EUR/km = EUR, m × m = m². A temperature only scales by a plain number.
            guard (lhs.units.hasTemperature && rhs.units.isEmpty == false) == false,
                  (rhs.units.hasTemperature && lhs.units.isEmpty == false) == false else { throw CalculatorError.incompatibleUnits }
            if operation == .divide, rhs.amount == 0 { throw CalculatorError.divisionByZero }
            if rhs.units.isEmpty || lhs.units.isEmpty && operation == .multiply {
                // A plain number scales the other side and leaves its units as written (2 ha × 2 = 4 ha).
                let amount = operation == .multiply ? lhs.amount * rhs.amount : lhs.amount / rhs.amount
                guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
                return CalculationValue(amount: amount, units: lhs.units.isEmpty ? rhs.units : lhs.units, usedRates: lhs.usedRates || rhs.usedRates)
            }
            let left = lhs.units.expandingAreasWithFactor()
            let right = try converter.aligned(rhs, to: lhs.units)
            var amount = operation == .multiply ? lhs.amount * left.factor * right.amount : lhs.amount * left.factor / right.amount
            let combined = left.expression.multiplied(by: operation == .multiply ? right.units : right.units.inverted()).collapsingAreas()
            amount *= combined.factor
            guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
            return CalculationValue(amount: amount, units: combined.expression, usedRates: lhs.usedRates || right.usedRates)
        case .modulo:
            guard rhs.units.isEmpty else { throw CalculatorError.incompatibleUnits }
            guard rhs.amount != 0 else { throw CalculatorError.divisionByZero }
            return CalculationValue(amount: lhs.amount.truncatingRemainder(dividingBy: rhs.amount), units: lhs.units, usedRates: lhs.usedRates)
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
    case bitAnd, bitOr, bitXor, shiftLeft, shiftRight
    case leftParenthesis, rightParenthesis, comma, end
    case currency(UnitIdentifier)
}
