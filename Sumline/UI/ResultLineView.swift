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
                    // The diagnostic is shown inline (truncated); the full text is in the tooltip and VoiceOver label (F-010).
                    Button { onCorrect(line) } label: {
                        Label(message, systemImage: "exclamationmark.triangle")
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                        .buttonStyle(.plain)
                        .font(.system(size: fontSize * 0.85))
                        .foregroundStyle(SumlineAppearance.error)
                        .help("\(message) Click to suggest a fix.")
                        .accessibilityLabel("Error: \(message) Suggest a fix")
                        .accessibilityIdentifier("correct-\(line.id)")
                } else {
                    Color.clear.accessibilityHidden(true)
                }
            }
        }
        .font(.system(size: fontSize).weight(.medium).monospacedDigit())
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
