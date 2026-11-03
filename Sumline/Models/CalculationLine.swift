import Foundation

nonisolated struct CalculationLine: Identifiable, Equatable, Sendable {
    let id: Int
    let source: String
    let result: CalculationValue?
    let message: String?

    var displayResult: String? { formattedResult(precision: 4) }

    /// Units that don't combine, or a currency times another quantity (`km·EUR`): the AI offers a rewrite.
    var needsRewrite: Bool {
        result?.units.isSuspicious == true || message == CalculatorError.incompatibleUnits.localizedDescription
    }

    /// `precision` is the maximum number of decimals (trailing zeros are dropped).
    func formattedResult(precision: Int) -> String? {
        guard let result else { return nil }
        let fraction = FloatingPointFormatStyle<Double>().precision(.fractionLength(0...max(0, precision)))
        if let date = result.date, let zone = result.timeZone {
            var style = Date.FormatStyle.dateTime.weekday(.abbreviated).hour().minute()
            style.timeZone = zone
            return "\(date.formatted(style)) \(TimeZoneResolver.label(for: zone))"
        }
        if let date = result.date {
            return date.formatted(date: .abbreviated, time: .omitted)
        }
        if result.isPercent {
            return (result.amount * 100).formatted(fraction) + "%"
        }
        let radix = switch result.format {
        case .binary: (2, "0b")
        case .octal: (8, "0o")
        case .hexadecimal: (16, "0x")
        case .decimal, .scientific: (10, "")
        }
        // `prev / 3` after a hex line keeps the format but may not be whole: it falls back to decimal.
        let value = if radix.0 != 10, let whole = Int64(exactly: result.amount) {
            (whole < 0 ? "-" : "") + radix.1 + String(whole.magnitude, radix: radix.0, uppercase: true)
        } else {
            result.amount.formatted(result.format == .scientific ? fraction.notation(.scientific) : fraction)
        }
        guard result.units.isEmpty == false else { return value }
        return "\(value) \(result.units.displayName)"
    }
}

extension CalculationLine {
    /// The whole note for the clipboard: each line, then a tab and its result when it has one.
    static func clipboardText(for lines: [CalculationLine], precision: Int = 4) -> String {
        lines.map { line in line.formattedResult(precision: precision).map { "\(line.source)\t\($0)" } ?? line.source }.joined(separator: "\n")
    }
}
