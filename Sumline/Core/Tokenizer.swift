import Foundation

nonisolated enum Tokenizer {
    static func tokenize(_ source: String) -> [Token] {
        let characters = Array(source)
        var result: [Token] = []
        var index = 0

        while index < characters.count {
            let character = characters[index]
            if character.isWhitespace {
                index += 1
            } else if character.isNumber || character == "." || character == "," {
                var number = String(character)
                index += 1
                while index < characters.count, characters[index].isNumber || characters[index] == "." || characters[index] == "," {
                    number.append(characters[index])
                    index += 1
                }
                if let value = numberValue(number) {
                    result.append(.number(value))
                } else {
                    result.append(.invalid(number))
                }
            } else if character.isLetter || character == "_" || character == "°" {
                var identifier = String(character)
                index += 1
                while index < characters.count, characters[index].isLetter || characters[index].isNumber || characters[index] == "_" {
                    identifier.append(characters[index])
                    index += 1
                }
                // "multiplied by", "divide by": the "by" is part of the operator.
                if identifier.lowercased() == "by", result.last == .multiply || result.last == .divide { continue }
                result.append(wordToken(for: identifier))
            } else {
                result.append(symbolToken(for: character))
                index += 1
            }
        }

        result.append(.end)
        return result
    }

    // shortcut: "," is a thousands separator only in strict 3-digit groups (1,000 / 12,345.6); otherwise a single
    // "," is a decimal comma (3,5). Upgrade to an explicit locale preference when Settings exist.
    static func numberValue(_ raw: String) -> Double? {
        let groups = raw.split(separator: ",", omittingEmptySubsequences: false)
        var normalized = raw
        if groups.count > 1 {
            let tail = groups.dropFirst()
            let isThousands = (1...3).contains(groups[0].count) && groups[0].allSatisfy(\.isNumber)
                && tail.enumerated().allSatisfy { offset, group in
                    let isLast = offset == tail.count - 1
                    let digits = isLast ? group.prefix { $0 != "." } : group
                    return digits.count == 3 && digits.allSatisfy(\.isNumber)
                }
            if isThousands {
                normalized = raw.replacingOccurrences(of: ",", with: "")
            } else if groups.count == 2, raw.contains(".") == false {
                normalized = raw.replacingOccurrences(of: ",", with: ".")
            } else {
                return nil
            }
        }
        guard normalized.filter({ $0 == "." }).count <= 1,
              let value = Double(normalized), value.isFinite else { return nil }
        return value
    }

    private static func wordToken(for word: String) -> Token {
        switch word.lowercased() {
        case "plus", "and", "with": .plus
        case "minus", "without", "subtract": .minus
        case "times", "mul", "multiplied": .multiply
        case "divide", "divided": .divide
        case "mod": .modulo
        default: .identifier(word)
        }
    }

    private static func symbolToken(for symbol: Character) -> Token {
        switch symbol {
        case "+": .plus
        case "-": .minus
        case "*", "×": .multiply
        case "/": .divide
        case "^": .power
        case "%": .percent
        case "(": .leftParenthesis
        case ")": .rightParenthesis
        case "$": .dollar
        case "€": .euro
        case "£": .pound
        default: .invalid(String(symbol))
        }
    }
}
