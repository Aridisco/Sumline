import AppKit
import SwiftUI

struct CalculatorDocumentView: View {
    let note: Note?
    let onTextChange: (String) -> Void
    let onExplain: (CalculationLine, String, [CalculationLine]) -> Void
    let onCorrect: (CalculationLine, String, [CalculationLine]) -> Void
    /// A SumTools rewrite waiting for Tab (apply) or Esc (discard).
    @Binding var preview: SumToolsPreview?
    var applyPreviewToken = 0
    @Binding var showsInspector: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var text = ""
    @State private var lines: [CalculationLine] = []
    @State private var lineFrames: [CGRect] = []
    @State private var caretLine = 0
    @State private var copiedLine: Int?
    @State private var jump: EditorJump?
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @AppStorage(SumlineSettings.aiEnabledKey) private var aiEnabled = true
    @AppStorage(SumlineSettings.inlineSuggestionsKey) private var inlineSuggestions = true
    @AppStorage(SumlineSettings.inlineSourceKey) private var inlineSource = "aiAndRules"
    @AppStorage(SumlineSettings.unitRewritesKey) private var unitRewrites = true
    @AppStorage(SumlineSettings.suggestionDelayKey) private var suggestionDelay = SumlineSettings.defaultSuggestionDelay
    @AppStorage(SumlineSettings.errorHighlightKey) private var errorHighlight = true
    @AppStorage(SumlineSettings.errorBarKey) private var errorBar = true
    @AppStorage(SumlineSettings.animationsKey) private var animations = true
    @AppStorage(SumlineSettings.emPixelsKey) private var emPixels = SumlineSettings.defaultEmPixels
    @AppStorage(SumlineSettings.ppiKey) private var ppi = SumlineSettings.defaultPPI
    @State private var ghostText: String?
    @State private var ghostReplacesLine = false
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
                    ghostReplacesLine: ghostReplacesLine,
                    fontSize: fontSize,
                    suggestionDelay: suggestionDelay,
                    animatesGhost: animations,
                    preview: preview,
                    applyPreviewToken: applyPreviewToken,
                    onPreviewApplied: { preview = nil },
                    onPreviewDiscarded: { preview = nil },
                    onTextChanged: { updatedText in
                        text = updatedText
                        updateResults()
                    },
                    onEligiblePause: requestPrediction,
                    onGhostDismissed: dismissPrediction,
                    onLineFramesChange: { lineFrames = $0 },
                    onCaretLineChange: { caretLine = $0 },
                    jump: jump
                )
                .background(alignment: .topLeading) { if errorHighlight { errorLineHighlights } }
                .accessibilityLabel("Calculation editor")

                ResultsColumnView(
                    lines: displayedLines,
                    lineFrames: lineFrames,
                    onExplain: { line in onExplain(line, text, lines) },
                    onCorrect: { line in onCorrect(line, text, lines) },
                    copiedLine: copiedLine,
                    onCopy: copyResult
                )
                .opacity(preview == nil ? 1 : 0.55)
                    .frame(width: min(190, max(110, geometry.size.width * 0.36)))
            }
            .background(alignment: .topLeading) { activeLine }
            }

            // The results column truncates long diagnostics; the caret's line shows its full text here.
            if errorBar, displayedLines.indices.contains(caretLine), let message = displayedLines[caretLine].message {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(SumlineAppearance.error)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 8)
                    .background(SumlineAppearance.sidebar)
                    .overlay(alignment: .top) {
                        Rectangle().fill(SumlineAppearance.hairline).frame(height: 1)
                    }
                    .accessibilityLabel("Error on line \(caretLine + 1): \(message)")
                    .accessibilityIdentifier("caretLineError")
            }
        }
        .background(SumlineAppearance.canvas)
        .animation(animations == false ? nil : reduceMotion ? .easeOut(duration: 0.14) : .smooth(duration: 0.28), value: note?.id)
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
        .onChange(of: emPixels) { updateResults() }
        .onChange(of: ppi) { updateResults() }
        .onChange(of: preview != nil) {
            guard preview != nil, let window = NSApp.keyWindow else { return }
            NSAccessibility.post(element: window, notification: .announcementRequested,
                                 userInfo: [.announcement: "Preview: press Tab to apply, Escape to discard"])
        }
        .focusedSceneValue(\.documentCommands, DocumentCommands(
            copyLineResult: {
                guard lines.indices.contains(caretLine), lines[caretLine].result != nil else { NSSound.beep(); return }
                copyResult(lines[caretLine])
            },
            copyAll: { copy(CalculationLine.clipboardText(for: lines, precision: precision)) }
        ))
        .onDisappear { dismissPrediction() }
        .inspector(isPresented: $showsInspector) {
            InspectorView(text: text, lines: lines, caretLine: caretLine) { jump = EditorJump(line: $0) }
                .inspectorColumnWidth(min: 240, ideal: 280, max: 360)
        }
    }

    /// The caret's line: a surface band across editor and results, and the logo's dash in the margin.
    private var activeLine: some View {
        ZStack(alignment: .topLeading) {
            if preview == nil, lineFrames.indices.contains(caretLine) {
                let frame = lineFrames[caretLine]
                Rectangle()
                    .fill(SumlineAppearance.sidebar)
                    .frame(height: frame.height)
                    .offset(y: frame.minY)
                Capsule()
                    .fill(SumlineAppearance.mark)
                    .frame(width: 12, height: 4)
                    .offset(x: 9, y: frame.minY + frame.height / 2 - 2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Soft tint behind lines with an error. The caret's line is left out so a half-typed `5 +` doesn't flash.
    private var errorLineHighlights: some View {
        let failing = displayedLines.filter { $0.message != nil && $0.id != caretLine && $0.id < lineFrames.count }
        return ZStack(alignment: .topLeading) {
            ForEach(failing) { line in
                let frame = lineFrames[line.id]
                Rectangle()
                    .fill(SumlineAppearance.error.opacity(0.08))
                    .frame(height: frame.height)
                    .offset(y: frame.minY)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .animation(animations ? .easeOut(duration: 0.2) : nil, value: failing.map(\.id))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// While a preview is shown the results follow it, dimmed, so you see what Tab would give.
    private var displayedLines: [CalculationLine] {
        guard let preview else { return lines }
        return CalculatorEngine(rates: rates.current).evaluate(document: preview.text)
    }

    private func copyResult(_ line: CalculationLine) {
        guard let result = line.formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard) else { return }
        copy(result)
        copiedLine = line.id
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            if copiedLine == line.id { copiedLine = nil }
        }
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
        if CalculatorEngine.usesCrypto(text) { Task { await rates.refreshCryptoIfNeeded() } }
        if text != note?.text {
            onTextChange(text)
        }
    }

    /// After a pause at the end of a line: a rewrite when its units look wrong (`km·EUR`), otherwise a completion.
    private func requestPrediction(_ document: String) {
        predictionTask?.cancel()
        ghostText = nil
        guard inlineSuggestions, preview == nil else { return }
        let index = caretLine
        let rulesOnly = inlineSource == "rules" || aiEnabled == false
        let current = lines
        predictionTask = Task { @MainActor in
            let service = SumlineAIService()
            var prediction: SumlinePrediction?
            if unitRewrites, current.indices.contains(index), current[index].needsRewrite {
                let snapshot = SumlineDocumentSnapshot(text: document, lines: current, noteTitle: note?.title ?? "")
                if let proposal = try? await service.correct(line: current[index], document: snapshot),
                   let fix = proposal.lines.first, fix != current[index].source {
                    // A fix that only adds to the end (`/km`) reads best as an ordinary completion.
                    let source = current[index].source
                    prediction = fix.hasPrefix(source)
                        ? SumlinePrediction(continuation: String(fix.dropFirst(source.count)), source: proposal.source)
                        : SumlinePrediction(continuation: fix, source: proposal.source, replacesLine: true)
                }
            } else if rulesOnly {
                let sources = document.components(separatedBy: .newlines)
                if sources.indices.contains(index) {
                    prediction = SumlinePredictionRules.ruleCompletion(for: sources[index], in: sources, at: index)
                        .map { SumlinePrediction(continuation: $0, source: .localFallback) }
                }
            } else {
                prediction = try? await service.predictCompletion(for: document, line: index)
            }
            guard Task.isCancelled == false, text == document else { return }
            ghostReplacesLine = prediction?.replacesLine ?? false
            ghostText = prediction?.continuation
        }
    }

    private func dismissPrediction() {
        predictionTask?.cancel()
        predictionTask = nil
        ghostText = nil
    }
}
