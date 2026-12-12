import Foundation

nonisolated struct CalculatorEngine: Sendable {
    private let converter: UnitConverter
    /// The global library from Settings; a note's own `f(x) = …` lines override these.
    private let globalFunctions: [String: UserFunction]

    init(rates: CurrencyRates = .builtIn, emPixels: Double = SumlineSettings.emPixels, ppi: Double = SumlineSettings.ppi,
         functionLibrary: String = SumlineSettings.functionLibrary) {
        converter = UnitConverter(rates: rates, emPixels: emPixels, ppi: ppi)
        globalFunctions = UserFunction.library(from: functionLibrary).filter { Self.isReserved($0.key) == false }
    }

    func evaluate(document: String, now: Date = .now) -> [CalculationLine] {
        let sourceLines = document.components(separatedBy: .newlines)
        var variables: [String: CalculationValue] = [:]
        var previous: CalculationValue?
        var aggregates = Aggregates()
        var functions = globalFunctions
        // Variables whose assignment failed, with their 1-based line, so later lines can point at the cause.
        var failed: [String: Int] = [:]

        return sourceLines.enumerated().map { index, rawLine in
            // Only a truly blank line ends a sum/average block; comment-only lines do not.
            guard rawLine.trimmingCharacters(in: .whitespaces).isEmpty == false else {
                aggregates.block.removeAll()
                return CalculationLine(id: index, source: rawLine, result: nil, message: nil)
            }
            let line = Self.calculableText(of: rawLine)
            // A heading starts a new subtotal section; blank lines don't.
            if line.hasPrefix("#") { aggregates.section.removeAll() }
            guard line.isEmpty == false, line.hasPrefix("#") == false else {
                return CalculationLine(id: index, source: rawLine, result: nil, message: nil)
            }

            let expression = Self.removingLabel(from: line)
            if let definition = UserFunction.definition(in: expression) {
                guard Self.isReserved(definition.name) == false else {
                    let error = CalculatorError.reservedName(definition.name)
                    return CalculationLine(id: index, source: rawLine, result: nil, message: error.localizedDescription,
                                           errorRange: Self.diagnosticRange(in: rawLine, for: error, isAssignment: false))
                }
                functions[definition.name.lowercased()] = definition.function
                return CalculationLine(id: index, source: rawLine, result: nil, message: nil)
            }
            let assigned = assignment(in: expression)
            // A failed assignment must not leave an older value behind for later lines to use silently.
            func markFailed(_ name: String) {
                variables[name.lowercased()] = nil
                failed[name.lowercased()] = index + 1
            }
            do {
                let evaluated: CalculationValue
                if let assignment = assigned {
                    guard Self.isReserved(assignment.name) == false else { throw CalculatorError.reservedName(assignment.name) }
                    let value = try evaluateExpression(assignment.expression, variables: variables, functions: functions, previous: previous, aggregates: aggregates, now: now)
                    variables[assignment.name.lowercased()] = value
                    failed[assignment.name.lowercased()] = nil
                    evaluated = value
                } else {
                    if let name = Self.multiWordAssignmentName(in: expression) { throw CalculatorError.invalidVariableName(name) }
                    evaluated = try evaluateExpression(expression, variables: variables, functions: functions, previous: previous, aggregates: aggregates, now: now)
                }
                previous = evaluated
                switch (assigned?.expression ?? expression).lowercased() {
                case "subtotal":
                    // A subtotal closes its section and feeds `total`; `sum` doesn't count it again.
                    aggregates.section.removeAll()
                    aggregates.subtotals.append(evaluated)
                case "total" where aggregates.subtotals.isEmpty == false:
                    aggregates.subtotals.removeAll()
                    aggregates.block.append(evaluated)
                    aggregates.section.append(evaluated)
                default:
                    aggregates.block.append(evaluated)
                    aggregates.section.append(evaluated)
                }
                return CalculationLine(id: index, source: rawLine, result: evaluated, message: nil)
            } catch let error as CalculatorError {
                var error = error
                if case let .unknownVariable(name) = error, let failedLine = failed[name.lowercased()] {
                    error = .dependsOnError(name: name, line: failedLine)
                } else if case .unknownVariable = error, Self.isPlainText(line) {
                    // A line of plain words ("Groceries", "MOTO") is text, not a broken calculation (F-002).
                    return CalculationLine(id: index, source: rawLine, result: nil, message: nil)
                }
                if let assigned { markFailed(assigned.name) }
                return CalculationLine(id: index, source: rawLine, result: nil, message: error.localizedDescription,
                                       errorRange: Self.diagnosticRange(in: rawLine, for: error, isAssignment: assigned != nil))
            } catch {
                if let assigned { markFailed(assigned.name) }
                let error = CalculatorError.invalidExpression
                return CalculationLine(id: index, source: rawLine, result: nil, message: error.localizedDescription,
                                       errorRange: Self.diagnosticRange(in: rawLine, for: error, isAssignment: assigned != nil))
            }
        }
    }

    private static func diagnosticRange(in source: String, for error: CalculatorError, isAssignment: Bool) -> NSRange? {
        // Mask quoted comments without changing offsets between the calculation and the editor's UTF-16 storage.
        let masked = NSMutableString(string: source)
        for match in source.matches(of: /"[^"]*"/) {
            let range = NSRange(match.range, in: source)
            masked.replaceCharacters(in: range, with: String(repeating: " ", count: range.length))
        }
        let comment = masked.range(of: "//").location
        let limit = comment == NSNotFound ? masked.length : comment
        let calculation = masked.substring(to: limit).trimmingCharacters(in: .whitespaces)
        let body = removingLabel(from: calculation)
        let bodyRange = masked.range(of: body, options: .backwards, range: NSRange(location: 0, length: limit))
        guard bodyRange.location != NSNotFound, bodyRange.length > 0 else { return nil }
        if case let .invalidVariableName(name) = error {
            let nameRange = masked.range(of: name, range: bodyRange)
            return nameRange.location == NSNotFound ? bodyRange : nameRange
        }
        let expression: String
        if case .reservedName = error {
            expression = body
        } else if isAssignment, let equals = body.firstIndex(of: "=") {
            expression = body[body.index(after: equals)...].trimmingCharacters(in: .whitespaces)
        } else {
            expression = body
        }
        guard !expression.isEmpty else { return bodyRange }
        let expressionRange = masked.range(of: expression, options: .backwards, range: bodyRange)
        guard expressionRange.location != NSNotFound else { return bodyRange }

        let tokenText: String?
        switch error {
        case let .unknownVariable(name), let .dependsOnError(name, _), let .reservedName(name),
             let .wrongArgumentCount(name, _), let .recursiveFunction(name), let .missingRate(name),
             let .missingOperand(name):
            tokenText = name
        default:
            tokenText = nil
        }
        guard tokenText != nil || error == .invalidExpression else { return expressionRange }
        let matches = Tokenizer.tokenizeWithRanges(expression).compactMap { token, offsets -> NSRange? in
            let start = expression.index(expression.startIndex, offsetBy: offsets.lowerBound)
            let end = expression.index(expression.startIndex, offsetBy: offsets.upperBound)
            let range = NSRange(start..<end, in: expression)
            if let tokenText {
                guard expression[start..<end].caseInsensitiveCompare(tokenText) == .orderedSame else { return nil }
            } else {
                guard case .invalid = token else { return nil }
            }
            return NSRange(location: expressionRange.location + range.location, length: range.length)
        }
        if case .missingOperand = error { return matches.last ?? expressionRange }
        return matches.count == 1 ? matches.first : expressionRange
    }

    func explanationSteps(for line: CalculationLine, in document: [CalculationLine]) -> [String] {
        var assignments: [String: (name: String, result: String)] = [:]
        for candidate in document where candidate.id < line.id {
            let expression = Self.removingLabel(from: Self.calculableText(of: candidate.source))
            guard let assignment = assignment(in: expression),
                  let result = candidate.displayResult else { continue }
            assignments[assignment.name.lowercased()] = (assignment.name, result)
        }

        let expression = Self.removingLabel(from: Self.calculableText(of: line.source))
        let source = assignment(in: expression)?.expression ?? expression
        var seen = Set<String>()
        var steps: [String] = []
        for token in Tokenizer.tokenize(source) {
            guard case let .identifier(identifier) = token else { continue }
            let key = identifier.lowercased()
            guard seen.insert(key).inserted, let dependency = assignments[key] else { continue }
            steps.append("Uses \(dependency.name) = \(dependency.result)")
        }
        if let result = line.displayResult {
            steps.append("Result: \(result)")
        } else if let message = line.message {
            steps.append("Error: \(message)")
        } else {
            steps.append("This line has no result.")
        }
        return steps
    }

    /// Values the aggregate keywords read: `sum`/`avg` the block since a blank line, `subtotal` the section since a heading
    /// or the last subtotal, `total` the subtotals (or, with none, the block, as `sum`).
    private struct Aggregates {
        var block: [CalculationValue] = []
        var section: [CalculationValue] = []
        var subtotals: [CalculationValue] = []
    }

    private func evaluateExpression(_ original: String, variables: [String: CalculationValue], functions: [String: UserFunction], previous: CalculationValue?, aggregates: Aggregates, now: Date) throws -> CalculationValue {
        // Keywords match case-insensitively, but the parser gets the original case: `2M` is a million, `2m` metres.
        let source = original.replacingOccurrences(of: " per person", with: "", options: .caseInsensitive)
        let expression = source.lowercased()
        if expression == "prev" {
            guard let previous else { throw CalculatorError.invalidExpression }
            return previous
        }
        if expression == "subtotal" {
            return try aggregate(aggregates.section, averaging: false)
        }
        if expression == "total", aggregates.subtotals.isEmpty == false {
            return try aggregate(aggregates.subtotals, averaging: false)
        }
        if expression == "sum" || expression == "total" {
            return try aggregate(aggregates.block, averaging: false)
        }
        if expression == "avg" || expression == "average" {
            return try aggregate(aggregates.block, averaging: true)
        }
        if let match = source.wholeMatch(of: /(?i)(.+?)\s+in\s+(bin|binary|oct|octal|hex|hexadecimal|sci|scientific)/),
           let format = DisplayFormat(name: String(match.2)) {
            var value = try evaluateExpression(String(match.1), variables: variables, functions: functions, previous: previous, aggregates: aggregates, now: now)
            guard value.date == nil, value.isPercent == false else { throw CalculatorError.invalidExpression }
            value.format = format
            return value
        }
        if expression.hasPrefix("sum in ") {
            return try convertedSum(expression, values: aggregates.block)
        }
        if let base = Self.dateBases.first(where: { expression == $0 || expression.hasPrefix($0 + " ") }) {
            return try relativeDate(from: base, offset: String(expression.dropFirst(base.count)), now: now)
        }
        if let time = try clockTime(expression, now: now) {
            return time
        }
        if let percent = try percentExpression(source, variables: variables, functions: functions) {
            return percent
        }
        if let conversion = splitConversion(source) {
            var parser = ExpressionParser(expression: conversion.left, variables: variables, converter: converter, functions: functions)
            return try converter.converted(parser.parse(), to: conversion.destination)
        }
        var parser = ExpressionParser(expression: source, variables: variables, converter: converter, functions: functions)
        return try parser.parse()
    }

    private func aggregate(_ values: [CalculationValue], averaging: Bool) throws -> CalculationValue {
        guard let first = values.first else { return .zero }
        guard values.allSatisfy({ $0.date == nil }) else { throw CalculatorError.incompatibleUnits }
        let total = try values.dropFirst().reduce(first) { partial, value in
            let normalized = try converter.normalized(value, to: partial.units)
            let amount = partial.amount + normalized.amount
            guard amount.isFinite else { throw CalculatorError.nonFiniteResult }
            return CalculationValue(amount: amount, units: partial.units.isEmpty ? value.units : partial.units, usedRates: partial.usedRates || normalized.usedRates)
        }
        let result = averaging ? CalculationValue(amount: total.amount / Double(values.count), units: total.units, usedRates: total.usedRates) : total
        guard result.amount.isFinite else { throw CalculatorError.nonFiniteResult }
        return result
    }

    private func percentExpression(_ expression: String, variables: [String: CalculationValue], functions: [String: UserFunction]) throws -> CalculationValue? {
        let tokens = expression.split(separator: " ").map(String.init)
        guard tokens.count >= 3,
              let percentage = Double(tokens[0].replacingOccurrences(of: "%", with: "")),
              percentage.isFinite else { return nil }
        let words = tokens.map { $0.lowercased() }
        if tokens.count >= 5, words[1] == "of", words[2] == "what", words[3] == "is" {
            guard percentage != 0 else { throw CalculatorError.divisionByZero }
            var parser = ExpressionParser(expression: tokens.dropFirst(4).joined(separator: " "), variables: variables, converter: converter, functions: functions)
            var value = try parser.parse()
            value.amount /= percentage / 100
            guard value.amount.isFinite else { throw CalculatorError.nonFiniteResult }
            return value
        }
        if words[1] == "off" || words[1] == "on" {
            var parser = ExpressionParser(expression: tokens.dropFirst(2).joined(separator: " "), variables: variables, converter: converter, functions: functions)
            var value = try parser.parse()
            value.amount *= words[1] == "off" ? 1 - percentage / 100 : 1 + percentage / 100
            guard value.amount.isFinite else { throw CalculatorError.nonFiniteResult }
            return value
        }
        if words[1] == "of", tokens.count >= 3 {
            var parser = ExpressionParser(expression: tokens.dropFirst(2).joined(separator: " "), variables: variables, converter: converter, functions: functions)
            var value = try parser.parse()
            value.amount *= percentage / 100
            guard value.amount.isFinite else { throw CalculatorError.nonFiniteResult }
            return value
        }
        return nil
    }

    private static let dateBases = ["next friday", "today", "tomorrow", "yesterday"]

    // sum/total/avg/prev stay usable as names ("Total = ..."): they are keywords only as a whole line.
    private static let reservedWords = Set(["pi", "e", "next", "in", "of", "on", "off", "per", "by", "now", "time", "fromunix"] + dateBases)

    /// Constants, keywords, operator words and unit names cannot be variables: `e = 5` or `m = 3` would be shadowed or ambiguous.
    private static func isReserved(_ name: String) -> Bool {
        reservedWords.contains(name.lowercased())
            || UnitIdentifier.parse(name) != nil
            || MathFunction(name: name) != nil
            || Tokenizer.tokenize(name).first != .identifier(name)
    }

    private func relativeDate(from base: String, offset: String, now: Date) throws -> CalculationValue {
        let calendar = Calendar.current
        let start: Date?
        switch base {
        case "next friday": start = calendar.nextDate(after: now, matching: DateComponents(weekday: 6), matchingPolicy: .nextTime)
        case "tomorrow": start = calendar.date(byAdding: .day, value: 1, to: now)
        case "yesterday": start = calendar.date(byAdding: .day, value: -1, to: now)
        default: start = now
        }
        guard let start else { throw CalculatorError.invalidExpression }

        let parts = offset.split(separator: " ")
        guard parts.isEmpty == false else { return CalculationValue(amount: start.timeIntervalSince1970, unit: nil, date: start) }
        // Whole, unsigned amounts only: "today + 2.5 weeks" is rejected rather than rounded.
        guard parts.count == 3, parts[0] == "+" || parts[0] == "-",
              parts[1].allSatisfy(\.isNumber), let magnitude = Int(parts[1]) else {
            throw CalculatorError.invalidExpression
        }
        let amount = parts[0] == "-" ? -magnitude : magnitude
        let component: Calendar.Component
        var value = amount
        switch parts[2] {
        case "day", "days": component = .day
        case "week", "weeks":
            let (days, overflow) = amount.multipliedReportingOverflow(by: 7)
            guard overflow == false else { throw CalculatorError.invalidExpression }
            component = .day
            value = days
        case "month", "months": component = .month
        case "year", "years": component = .year
        default: throw CalculatorError.invalidExpression
        }
        guard let date = calendar.date(byAdding: component, value: value, to: start) else { throw CalculatorError.invalidExpression }
        return CalculationValue(amount: date.timeIntervalSince1970, unit: nil, date: date)
    }

    /// Drops "quoted text" and a trailing // comment (F-004), so `Rent = 850 EUR // March` still calculates.
    static func calculableText(of line: String) -> String {
        var text = line.replacingOccurrences(of: #""[^"]*""#, with: " ", options: .regularExpression)
        if text.trimmingCharacters(in: .whitespaces).hasPrefix("#") == false, let comment = text.range(of: "//") {
            text = String(text[..<comment.lowerBound])
        }
        return text.trimmingCharacters(in: .whitespaces)
    }

    /// `2:30 pm HKT in Berlin`, `9:00 in New York`, `now in Tokyo`. Returns nil when the line is not a clock time.
    private func clockTime(_ expression: String, now: Date) throws -> CalculationValue? {
        guard let match = expression.wholeMatch(of: /(now|time|(\d{1,2})(?::(\d{2}))?\s*(am|pm)?)(?:\s+(.+?))?\s+in\s+(.+)/) else { return nil }
        // A bare number ("5 in cm") is a unit conversion, not a time.
        guard match.1 == "now" || match.1 == "time" || match.3 != nil || match.4 != nil,
              let destination = TimeZoneResolver.zone(named: String(match.6)) else { return nil }
        let sourceZone = try match.5.map { name in
            guard let zone = TimeZoneResolver.zone(named: String(name)) else { throw CalculatorError.unknownTimeZone(String(name)) }
            return zone
        } ?? .current
        var date = now
        if let hourText = match.2, var hour = Int(hourText) {
            let minute = match.3.flatMap { Int($0) } ?? 0
            guard minute < 60, match.4 == nil ? hour < 24 : (1...12).contains(hour) else { throw CalculatorError.invalidExpression }
            if match.4 == "pm", hour < 12 { hour += 12 }
            if match.4 == "am", hour == 12 { hour = 0 }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = sourceZone
            guard let resolved = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: now) else { throw CalculatorError.invalidExpression }
            date = resolved
        }
        return CalculationValue(amount: date.timeIntervalSince1970, unit: nil, date: date, timeZone: destination)
    }

    /// The note names a coin (`BTC`, `bitcoin`, `₿`), so crypto prices are worth fetching.
    static func usesCrypto(_ document: String) -> Bool {
        Tokenizer.tokenize(document).contains { token in
            switch token {
            case let .identifier(name): UnitIdentifier.parse(name)?.isCrypto == true
            case let .currency(unit): unit.isCrypto
            default: false
            }
        }
    }

    static func isPlainText(_ line: String) -> Bool {
        line.contains { $0.isNumber || "+-*/^%=()$€£".contains($0) } == false
    }

    static func removingLabel(from line: String) -> String {
        // "Label: value" needs a space after the colon, so clock times like 2:30 are not split.
        guard let colon = line.range(of: ": ")?.lowerBound ?? (line.hasSuffix(":") ? line.index(before: line.endIndex) : nil) else { return line }
        return String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
    }

    private func assignment(in expression: String) -> (name: String, expression: String)? {
        guard let equal = expression.firstIndex(of: "=") else { return nil }
        let name = String(expression[..<equal]).trimmingCharacters(in: .whitespaces)
        let value = String(expression[expression.index(after: equal)...]).trimmingCharacters(in: .whitespaces)
        guard name.range(of: "^[A-Za-z_][A-Za-z0-9_]*$", options: .regularExpression) != nil else { return nil }
        return (name, value)
    }

    /// `per person = …`: looks like an assignment, but the name has spaces.
    private static func multiWordAssignmentName(in expression: String) -> String? {
        guard let equal = expression.firstIndex(of: "=") else { return nil }
        let name = expression[..<equal].trimmingCharacters(in: .whitespaces)
        guard name.contains(" "), name.range(of: "^[A-Za-z_][A-Za-z0-9_ ]*$", options: .regularExpression) != nil else { return nil }
        return name.split(separator: " ").joined(separator: " ")
    }

    private func splitConversion(_ expression: String) -> (left: String, destination: UnitExpression)? {
        guard let separator = expression.range(of: " in ", options: .caseInsensitive),
              expression[separator.upperBound...].range(of: " in ", options: .caseInsensitive) == nil,
              let destination = UnitExpression.parse(String(expression[separator.upperBound...])) else { return nil }
        return (String(expression[..<separator.lowerBound]), destination)
    }

    private func convertedSum(_ expression: String, values: [CalculationValue]) throws -> CalculationValue {
        let parts = expression.components(separatedBy: " - ")
        guard parts.count <= 2 else { throw CalculatorError.invalidExpression }
        let conversion = parts[0].components(separatedBy: " in ")
        guard conversion.count == 2, let destination = UnitIdentifier.parse(conversion[1]) else {
            throw CalculatorError.invalidExpression
        }
        var total = try converter.converted(aggregate(values, averaging: false), to: destination)
        if parts.count == 2 {
            guard let percent = Double(parts[1].replacingOccurrences(of: "%", with: "")), percent.isFinite else {
                throw CalculatorError.invalidExpression
            }
            total.amount *= 1 - percent / 100
            guard total.amount.isFinite else { throw CalculatorError.nonFiniteResult }
        }
        return total
    }
}
