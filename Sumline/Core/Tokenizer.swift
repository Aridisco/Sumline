import Foundation

nonisolated enum Tokenizer {
    static func tokenize(_ source: String) -> [Token] { tokenizeWithRanges(source).map(\.token) }

    /// Each token with the range of `Character` offsets it was read from (the editor colors by these).
    static func tokenizeWithRanges(_ source: String) -> [(token: Token, range: Range<Int>)] {
        let characters = Array(source)
        var result: [Token] = []
        var ranges: [Range<Int>] = []
        var index = 0

        while index < characters.count {
            let start = index
            defer { while ranges.count < result.count { ranges.append(start..<index) } }
            let character = characters[index]
            if character.isWhitespace {
                index += 1
            } else if character == "0", index + 2 < characters.count,
                      let radix = ["b": 2, "o": 8, "x": 16][characters[index + 1]],
                      characters[index + 2].hexDigitValue.map({ $0 < radix }) == true {
                // 0b110, 0o17, 0x1F: lowercase prefixes only, so "0B" stays zero bytes.
                index += 2
                var digits = ""
                while index < characters.count, let digit = characters[index].hexDigitValue, digit < radix {
                    digits.append(characters[index])
                    index += 1
                }
                result.append(Int(digits, radix: radix).map { .number(Double($0)) } ?? .invalid(digits))
            } else if character.isNumber || character == "." || character == "," && isArgumentComma(characters, at: index) == false {
                var number = String(character)
                index += 1
                while index < characters.count, characters[index].isNumber || characters[index] == "."
                        || characters[index] == "," && isArgumentComma(characters, at: index) == false
                        || isSpaceGroup(characters, at: index, after: number) {
                    number.append(characters[index])
                    index += 1
                }
                number.removeAll { $0 == " " }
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
            } else if (character == "<" || character == ">"), index + 1 < characters.count, characters[index + 1] == character {
                result.append(character == "<" ? .shiftLeft : .shiftRight)
                index += 2
            } else {
                result.append(symbolToken(for: character))
                index += 1
            }
        }

        result.append(.end)
        ranges.append(characters.count..<characters.count)
        return Array(zip(result, ranges)).map { (token: $0, range: $1) }
    }

    /// `root(3, 27)`: a comma followed by a space (or the end) separates arguments; `1,000` and `3,5` stay numbers.
    private static func isArgumentComma(_ characters: [Character], at index: Int) -> Bool {
        index + 1 == characters.count || characters[index + 1].isWhitespace
    }

    /// `5 300`, `1 000 000`: one space before exactly three digits groups the thousands of a whole number.
    private static func isSpaceGroup(_ characters: [Character], at index: Int, after number: String) -> Bool {
        let groups = number.split(separator: " ", omittingEmptySubsequences: false)
        guard characters[index] == " ", groups[0].count <= 3, groups.allSatisfy({ $0.allSatisfy(\.isNumber) }) else { return false }
        let next = characters.dropFirst(index + 1).prefix(4)
        return next.prefix(3).count == 3 && next.prefix(3).allSatisfy(\.isNumber) && next.dropFirst(3).allSatisfy { $0.isNumber == false }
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
        case "xor": .bitXor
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
        case "&": .bitAnd
        case "|": .bitOr
        case "(": .leftParenthesis
        case ")": .rightParenthesis
        case ",": .comma
        default:
            // $ € £ ¥ ₹ ₩ ₺ ₪ ฿ ₱ before or after an amount.
            if let unit = UnitIdentifier.parse(String(symbol)), unit.family == .currency { .currency(unit) } else { .invalid(String(symbol)) }
        }
    }
}
