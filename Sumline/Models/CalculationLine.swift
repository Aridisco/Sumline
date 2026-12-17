import Foundation

nonisolated struct CalculationLine: Identifiable, Equatable, Sendable {
    let id: Int
    let source: String
    let result: CalculationValue?
    let message: String?
    /// UTF-16 range relative to source, so AppKit can draw the error without interpreting the calculation again.
    let errorRange: NSRange?

    init(id: Int, source: String, result: CalculationValue?, message: String?, errorRange: NSRange? = nil) {
        self.id = id
        self.source = source
        self.result = result
        self.message = message
        self.errorRange = errorRange
    }

    static func documentErrorRanges(_ lines: [CalculationLine]) -> [NSRange] {
        var offset = 0
        var ranges: [NSRange] = []
        for line in lines {
            if let range = line.errorRange {
                ranges.append(NSRange(location: offset + range.location, length: range.length))
            }
            offset += line.source.utf16.count + 1
        }
        return ranges
    }

    var displayResult: String? { formattedResult(precision: 4) }

    /// An error of its own, not a line that only fails because an earlier one did (`Depends on line 4`).
    var isRootError: Bool { message.map { $0.hasPrefix("Depends on") == false } ?? false }

    /// Units that don't combine, or a currency times another quantity (`km·EUR`): the AI offers a rewrite.
    var needsRewrite: Bool {
        result?.units.isSuspicious == true || message == CalculatorError.incompatibleUnits.localizedDescription
    }

    /// `precision` is the maximum number of decimals (trailing zeros are dropped).
    /// `notation` applies to plain decimal results; bases, dates and percentages keep their own form.
    func formattedResult(precision: Int, notation: NumberNotation = SumlineSettings.notation) -> String? {
        guard let result else { return nil }
        let fraction = FloatingPointFormatStyle<Double>().precision(.fractionLength(0...max(0, precision)))
        if let date = result.date, let zone = result.timeZone {
            var style = Date.FormatStyle.dateTime.weekday(.abbreviated).hour().minute()
            style.timeZone = zone
            return "\(date.formatted(style)) \(TimeZoneResolver.label(for: zone))"
        }
        if let date = result.date {
            return date.formatted(date: .abbreviated, time: result.format == .dateTime ? .shortened : .omitted)
        }
        if result.isPercent {
            return (result.amount * 100).formatted(fraction) + "%"
        }
        let radix = switch result.format {
        case .binary: (2, "0b")
        case .octal: (8, "0o")
        case .hexadecimal: (16, "0x")
        case .decimal, .scientific, .dateTime: (10, "")
        }
        let value = if radix.0 != 10, let text = Self.radixText(result.amount, radix: radix.0, prefix: radix.1, precision: precision) {
            text
        } else if result.format == .scientific || notation == .scientific {
            Self.exponential(result.amount, precision: precision, step: 1)
        } else if notation == .engineering {
            Self.exponential(result.amount, precision: precision, step: 3)
        } else {
            result.amount.formatted(fraction)
        }
        guard result.units.isEmpty == false else { return value }
        return "\(value) \(result.units.displayName)"
    }

    /// `0x1.8`, `-0b101.01`: the fraction gets about as many digits as `precision` decimals carry (trailing zeros dropped).
    /// nil when the integer part doesn't fit, so the caller shows plain decimal.
    private static func radixText(_ amount: Double, radix: Int, prefix: String, precision: Int) -> String? {
        let magnitude = Swift.abs(amount)
        guard magnitude < 9e18 else { return nil }
        let whole = UInt64(magnitude)
        var fraction = magnitude - Double(whole)
        var digits = ""
        let count = Int((Double(max(0, precision)) * Foundation.log(10.0) / Foundation.log(Double(radix))).rounded(.up))
        for _ in 0..<count where fraction > 0 {
            fraction *= Double(radix)
            let digit = Int(fraction)
            digits += String(digit, radix: radix, uppercase: true)
            fraction -= Double(digit)
        }
        while digits.hasSuffix("0") { digits.removeLast() }
        let sign = amount < 0 && (whole > 0 || digits.isEmpty == false) ? "-" : ""
        return sign + prefix + String(whole, radix: radix, uppercase: true) + (digits.isEmpty ? "" : "." + digits)
    }

    /// `5.3 × 10³`, `-1.25 × 10⁻⁴`; the mantissa keeps `precision` decimals like any other result.
    /// `step` 1 is scientific (1 ≤ mantissa < 10); 3 is engineering (exponent a multiple of 3, 1 ≤ mantissa < 1000).
    private static func exponential(_ amount: Double, precision: Int, step: Int) -> String {
        guard amount != 0, amount.isFinite else { return amount.isFinite ? "0" : amount.formatted() }
        let scale = Foundation.pow(10, Double(max(0, precision)))
        let limit = Foundation.pow(10, Double(step))
        let magnitude = Int(Foundation.floor(Foundation.log10(Swift.abs(amount))))
        var exponent = Int(Foundation.floor(Double(magnitude) / Double(step))) * step
        var mantissa = (amount / Foundation.pow(10, Double(exponent)) * scale).rounded() / scale
        // 9.99996 rounds up to 10 (999.99996 to 1000): carry it into the exponent.
        if Swift.abs(mantissa) >= limit {
            mantissa /= limit
            exponent += step
        }
        let superscripts = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        let power = (exponent < 0 ? "⁻" : "") + String(exponent.magnitude).map { superscripts[$0.wholeNumberValue!] }
        return mantissa.formatted(.number.precision(.fractionLength(0...max(0, precision)))) + " × 10" + String(power)
    }
}

/// How plain decimal results are written (Settings › General).
nonisolated enum NumberNotation: String, CaseIterable, Sendable {
    case standard, scientific, engineering
}

extension CalculationLine {
    /// The whole note for the clipboard: each line, then a tab and its result when it has one.
    static func clipboardText(for lines: [CalculationLine], precision: Int = 4) -> String {
        lines.map { line in line.formattedResult(precision: precision).map { "\(line.source)\t\($0)" } ?? line.source }.joined(separator: "\n")
    }
}
