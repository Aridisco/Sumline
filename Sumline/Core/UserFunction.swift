import Foundation

/// `f(x, y) = x * y`: written in a note (valid below it) or in the global library in Settings.
nonisolated struct UserFunction: Equatable, Sendable {
    /// Lowercased, like variable keys.
    let parameters: [String]
    let body: String

    /// nil unless the whole line is `name(a, b) = body` with distinct parameter names and a body.
    static func definition(in expression: String) -> (name: String, function: UserFunction)? {
        guard let match = expression.wholeMatch(of: /\s*([A-Za-z_][A-Za-z0-9_]*)\s*\(([^()]*)\)\s*=(.*)/) else { return nil }
        let parameters = match.2.split(separator: ",", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        let body = match.3.trimmingCharacters(in: .whitespaces)
        guard body.isEmpty == false, Set(parameters).count == parameters.count,
              parameters.allSatisfy({ $0.wholeMatch(of: /[a-z_][a-z0-9_]*/) != nil }) else { return nil }
        return (String(match.1), UserFunction(parameters: parameters, body: body))
    }

    /// One definition per line; anything else (comments, blank lines, mistakes) is skipped. A later line wins.
    static func library(from text: String) -> [String: UserFunction] {
        var functions: [String: UserFunction] = [:]
        for line in text.components(separatedBy: .newlines) {
            guard let definition = definition(in: CalculatorEngine.calculableText(of: line)) else { continue }
            functions[definition.name.lowercased()] = definition.function
        }
        return functions
    }
}
