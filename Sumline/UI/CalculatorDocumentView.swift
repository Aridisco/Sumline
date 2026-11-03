import AppKit
import SwiftUI

struct CalculatorDocumentView: View {
    let note: Note?
    let onTextChange: (String) -> Void
    let onExplain: (CalculationLine, String, [CalculationLine]) -> Void
    let onCorrect: (CalculationLine, String, [CalculationLine]) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var text = ""
    @State private var lines: [CalculationLine] = []
    @State private var lineFrames: [CGRect] = []
    @State private var caretLine = 0
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @State private var ghostText: String?
    @State private var predictionTask: Task<Void, Never>?
    @Environment(CurrencyRateStore.self) private var rates

    var body: some View {
        VStack(spacing: 0) {
            // The results column gives way first when space is tight (e.g. sidebar open), so the editor stays usable.
            GeometryReader { geometry in
            HStack(alignment: .top, spacing: 0) {
                GhostTextEditor(
                    text: $text,
                    ghostText: ghostText,
                    fontSize: fontSize,
                    onTextChanged: { updatedText in
                        text = updatedText
                        updateResults()
                    },
                    onEligiblePause: requestPrediction,
                    onGhostDismissed: dismissPrediction,
                    onLineFramesChange: { lineFrames = $0 },
                    onCaretLineChange: { caretLine = $0 }
                )
                .accessibilityLabel("Calculation editor")

                Rectangle()
                    .fill(SumlineAppearance.hairline)
                    .frame(width: 1)
                    .accessibilityHidden(true)

                ResultsColumnView(
                    lines: lines,
                    lineFrames: lineFrames,
                    onExplain: { line in onExplain(line, text, lines) },
                    onCorrect: { line in onCorrect(line, text, lines) }
                )
                    .frame(width: min(190, max(110, geometry.size.width * 0.36)))
            }
            }

        }
        .background(SumlineAppearance.canvas)
        .animation(reduceMotion ? .easeOut(duration: 0.14) : .smooth(duration: 0.28), value: note?.id)
        .onAppear {
            replaceNote()
        }
        .onChange(of: note?.id) {
            replaceNote()
        }
        .onChange(of: note?.text) {
            guard note?.text != text else { return }
            replaceNote()
        }
        .onChange(of: rates.current) { updateResults() }
        .focusedSceneValue(\.documentCommands, DocumentCommands(
            copyLineResult: {
                guard lines.indices.contains(caretLine), let result = lines[caretLine].formattedResult(precision: precision) else { NSSound.beep(); return }
                copy(result)
            },
            copyAll: { copy(CalculationLine.clipboardText(for: lines, precision: precision)) }
        ))
        .onDisappear { dismissPrediction() }
    }

    private func copy(_ string: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
    }

    private func replaceNote() {
        dismissPrediction()
        text = note?.text ?? ""
        updateResults()
    }

    private func updateResults() {
        lines = CalculatorEngine(rates: rates.current).evaluate(document: text)
        if text != note?.text {
            onTextChange(text)
        }
    }

    private func requestPrediction(_ document: String) {
        predictionTask?.cancel()
        ghostText = nil
        predictionTask = Task { @MainActor in
            let prediction = try? await SumlineAIService().predictCompletion(for: document)
            guard Task.isCancelled == false, text == document else { return }
            ghostText = prediction?.continuation
        }
    }

    private func dismissPrediction() {
        predictionTask?.cancel()
        predictionTask = nil
        ghostText = nil
    }
}
