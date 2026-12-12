import AppKit
import SwiftUI

struct ResultLineView: View {
    let line: CalculationLine
    let onExplain: (CalculationLine) -> Void
    let onCorrect: (CalculationLine) -> Void
    var isShowingCopied = false
    let onCopy: (CalculationLine) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(CurrencyRateStore.self) private var rates
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @AppStorage(SumlineSettings.animationsKey) private var animations = true

    /// The number at full size; its unit small and raised, quieter unless the line is a total.
    private func styled(_ text: String, isTotal: Bool) -> Text {
        let size = isTotal ? (fontSize * 20 / 15).rounded() : fontSize
        let color = isTotal ? SumlineAppearance.accent : SumlineAppearance.result
        let number = Font(SumlineAppearance.editorFont(size: size, weight: isTotal ? .semibold : .regular) as CTFont)
        guard line.result?.date == nil, let split = text.lastIndex(of: " "),
              text[..<split].last?.isNumber == true, text[text.index(after: split)...].contains(where: \.isNumber) == false else {
            return Text(text).font(number).foregroundStyle(color)
        }
        let unit = Font(SumlineAppearance.editorFont(size: (size * 0.67).rounded()) as CTFont)
        let unitText = Text(" \(text[text.index(after: split)...])").font(unit)
            .foregroundStyle(isTotal ? color : SumlineAppearance.inkSecondary).baselineOffset((size * 0.35).rounded())
        return Text("\(Text(text[..<split]).font(number).foregroundStyle(color))\(unitText)")
    }

    private var fade: Animation? { animations ? .easeOut(duration: 0.18) : nil }

    var body: some View {
        Group {
            if isShowingCopied {
                Label("Copied", systemImage: "checkmark")
                    .foregroundStyle(SumlineAppearance.result)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.92, anchor: .trailing)))
                    .accessibilityLabel("Result copied")
            } else if let result = line.formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard) {
                let dependsOnRates = line.result?.usedRates == true
                // "≈" flags a currency conversion made with offline or outdated rates.
                // One click copies the value with its unit; the context menu keeps the other actions.
                // Totals (`sum`, `total`, …) are the one place results take the lime, a size up.
                let isTotal = NoteVariables.isAggregate(line.source)
                styled(dependsOnRates && rates.current.isStale ? "≈ \(result)" : result, isTotal: isTotal)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .onTapGesture { onCopy(line) }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(dependsOnRates && rates.current.isStale ? "Result: approximately \(result)" : "Result: \(result)")
                    .accessibilityHint("Copies the result")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onCopy(line) }
                    .help(dependsOnRates ? "\(rates.current.summary) Click to copy." : "Click to copy")
                    .accessibilityIdentifier("result-\(line.id)")
                    .contentTransition(reduceMotion ? .opacity : .numericText())
                    .animation(animations == false ? nil : reduceMotion ? .linear(duration: 0.12) : .smooth(duration: 0.2), value: result)
                    .transition(.opacity)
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
                        .transition(.opacity)
                } else {
                    Color.clear.accessibilityHidden(true)
                }
            }
        }
        // New results, errors and the "Copied" confirmation fade in and out instead of popping.
        .animation(fade, value: isShowingCopied)
        .animation(fade, value: line.message)
        .animation(fade, value: line.result == nil)
        .font(Font(SumlineAppearance.editorFont(size: fontSize) as CTFont))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .contentShape(Rectangle())
        .contextMenu {
            Group {
                if let result = line.formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard) {
                    // Copy lives here: .textSelection on the Text swallows the right-click and hides this menu.
                    Button("Copy Result", systemImage: "doc.on.doc") { onCopy(line) }
                        .disabled(result.isEmpty)
                    Button("Explain", systemImage: "text.magnifyingglass") { onExplain(line) }
                }
            }
            .labelStyle(.titleAndIcon)
        }
    }
}
