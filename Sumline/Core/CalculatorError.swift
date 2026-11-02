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
        }
    }
}
