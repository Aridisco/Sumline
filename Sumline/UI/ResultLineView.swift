import AppKit
import SwiftUI

struct ResultLineView: View {
    let line: CalculationLine
    let onExplain: (CalculationLine) -> Void
    let onCorrect: (CalculationLine) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CurrencyRateStore.self) private var rates
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize

    var body: some View {
        Group {
            if let result = line.formattedResult(precision: precision) {
                let dependsOnRates = line.result?.usedRates == true
                // "≈" flags a currency conversion made with offline or outdated rates.
                Text(dependsOnRates && rates.current.isStale ? "≈ \(result)" : result)
                    .foregroundStyle(SumlineAppearance.result)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(dependsOnRates && rates.current.isStale ? "Result: approximately \(result)" : "Result: \(result)")
                    .help(dependsOnRates ? rates.current.summary : "")
                    .accessibilityIdentifier("result-\(line.id)")
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? .linear(duration: 0.12) : .smooth(duration: 0.2), value: result)
            } else {
                if let message = line.message {
                    // The icon flags the error; the diagnostic itself is in the tooltip and the VoiceOver label (F-010).
                    Button("Fix", systemImage: "exclamationmark.triangle") { onCorrect(line) }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.orange)
                        .help("\(message) Click to suggest a fix.")
                        .accessibilityLabel("Error: \(message) Suggest a fix")
                        .accessibilityIdentifier("correct-\(line.id)")
                } else {
                    Color.clear.accessibilityHidden(true)
                }
            }
        }
        .font(.system(size: fontSize, design: .monospaced).weight(.medium))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .contentShape(Rectangle())
        .contextMenu {
            if let result = line.formattedResult(precision: precision) {
                // Copy lives here: .textSelection on the Text swallows the right-click and hides this menu.
                Button("Copy Result", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(result, forType: .string)
                }
                Button("Explain", systemImage: "text.magnifyingglass") { onExplain(line) }
            }
        }
    }
}
