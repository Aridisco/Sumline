import Foundation

nonisolated enum CalculatorError: LocalizedError, Equatable, Sendable {
    case invalidExpression
    case unknownVariable(String)
    case incompatibleUnits
    case reservedName(String)
    case missingRate(String)
    case unknownTimeZone(String)
    case divisionByZero
    case nonFiniteResult
    case invalidVariableName(String)
    case dependsOnError(name: String, line: Int)
    case missingOperand(String)
    case missingParenthesis
    case bitwiseNeedsWholeNumbers
    case bitwiseOverflow
    case recursiveFunction(String)
    case wrongArgumentCount(name: String, expected: Int)
    case tooDeeplyNested

    var errorDescription: String? {
        switch self {
        case .invalidExpression: "I could not understand this calculation."
        case let .unknownVariable(name): "Unknown variable: \(name)"
        case .incompatibleUnits: "These units cannot be combined."
        case let .unknownTimeZone(name): "Unknown time zone or city: \(name)"
        case let .missingRate(code): "No exchange rate is available for \(code)."
        case let .reservedName(name): "\(name) is a reserved word or unit and cannot be a variable name."
        case .divisionByZero: "Division by zero is not defined."
        case .nonFiniteResult: "This calculation does not produce a finite result."
        case let .invalidVariableName(name):
            "Variable names can’t contain spaces. Try \(name.split(separator: " ").joined(separator: "_"))."
        case let .dependsOnError(name, line): "Depends on \(name), which has an error on line \(line)."
        case let .missingOperand(symbol): "Missing a number after \(symbol)."
        case .missingParenthesis: "Missing a closing parenthesis."
        case .bitwiseNeedsWholeNumbers: "Bitwise operators need whole numbers without units."
        case .bitwiseOverflow: "This doesn’t fit in 64 bits."
        case let .recursiveFunction(name): "\(name) can’t call itself."
        case let .wrongArgumentCount(name, expected): "\(name) takes \(expected) \(expected == 1 ? "argument" : "arguments")."
        case .tooDeeplyNested: "This calculation is nested too deeply."
        }
    }
}
