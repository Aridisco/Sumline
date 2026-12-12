import AppKit
import SwiftUI

struct CalculatorDocumentView: View {
    let note: Note?
    let onTextChange: (String) -> Void
    let onHighlightsChange: ([NoteHighlight], UUID) -> Void
    let onExplain: (CalculationLine, String, [CalculationLine]) -> Void
    let onCorrect: (CalculationLine, String, [CalculationLine]) -> Void
    /// A SumTools rewrite waiting for Tab (apply) or Esc (discard).
    @Binding var preview: SumToolsPreview?
    /// Bumped by the proposal's Apply button; the editor applies on each change, as on Tab.
    @State private var applyPreviewToken = 0
    @Binding var showsInspector: Bool
    let inspectorWidth: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var text = ""
    @State private var lines: [CalculationLine] = []
    @State private var lineFrames: [CGRect] = []
    @State private var caretLine = 0
    @State private var copiedLine: Int?
    @State private var jump: EditorJump?
    @State private var emptyNoteExamples = EmptyNoteExamples()
    /// What the inspector reads, as a shared object so a keystroke redraws the inspector, not the editor around it.
    @State private var inspected = InspectedDocument()
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @AppStorage(SumlineSettings.aiEnabledKey) private var aiEnabled = true
    @AppStorage(SumlineSettings.inlineSuggestionsKey) private var inlineSuggestions = true
    @AppStorage(SumlineSettings.inlineSourceKey) private var inlineSource = "aiAndRules"
    @AppStorage(SumlineSettings.unitRewritesKey) private var unitRewrites = true
    @AppStorage(SumlineSettings.suggestionDelayKey) private var suggestionDelay = SumlineSettings.defaultSuggestionDelay
    @AppStorage(SumlineSettings.errorHighlightKey) private var errorHighlight = true
    @AppStorage(SumlineSettings.sectionNumbersKey) private var sectionNumbers = true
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
                let compact = geometry.size.width < 600
                let editorInset: CGFloat = compact ? 23 : 51
                let fontScale = max(1, fontSize / SumlineSettings.defaultFontSize)
                let resultShare = min(0.44, (compact ? 0.29 : 0.36) * fontScale)
                HStack(alignment: .top, spacing: 0) {
                    GhostTextEditor(
                        text: $text,
                        emptyNotePrompt: preview == nil ? emptyNoteExamples.prompt : nil,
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
                            emptyNoteExamples.update(for: note?.id, isEmpty: updatedText.isEmpty)
                            updateResults()
                        },
                        onEligiblePause: requestPrediction,
                        onGhostDismissed: dismissPrediction,
                        onLineFramesChange: { lineFrames = $0 },
                        onCaretLineChange: { caretLine = $0 },
                        jump: jump,
                        horizontalInset: editorInset,
                        titleCaption: titleCaption,
                        showsSectionNumbers: sectionNumbers,
                        errorRanges: preview == nil ? CalculationLine.documentErrorRanges(lines) : [],
                        highlightedVariable: preview == nil ? NoteVariables(text: text, functionLibrary: SumlineSettings.functionLibrary).focusedName(onLine: caretLine) : nil,
                        manualHighlights: note?.highlights ?? [],
                        onHighlightsChange: { highlights in
                            if let id = note?.id { onHighlightsChange(highlights, id) }
                        }
                    )
                    .background(alignment: .topLeading) { if errorHighlight, preview == nil { errorLineHighlights } }
                    .accessibilityLabel("Calculation editor")

                    ResultsColumnView(
                        lines: displayedLines,
                        lineFrames: lineFrames,
                        onExplain: { line in onExplain(line, text, lines) },
                        onCorrect: { line in onCorrect(line, text, lines) },
                        copiedLine: copiedLine,
                        onCopy: copyResult
                    )
                    .background(alignment: .topLeading) { resultRules }
                    .frame(width: min(190 * fontScale, max(92, geometry.size.width * resultShare)))
                }
                .background(alignment: .topLeading) {
                    activeLine(editorInset: editorInset)
                    reviewMarks(editorInset: editorInset)
                }
            }

            // The results column truncates long diagnostics; the caret's line shows its full text here.
            if errorBar, displayedLines.indices.contains(caretLine), let message = displayedLines[caretLine].message {
                VStack(alignment: .leading, spacing: 6) {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .foregroundStyle(SumlineAppearance.error)
                        .accessibilityLabel("Error on line \(caretLine + 1): \(message)")
                        .accessibilityIdentifier("caretLineError")
                    if preview == nil, lines.indices.contains(caretLine) {
                        Button("Fix with SumTools") { onCorrect(lines[caretLine], text, lines) }
                            .buttonStyle(SumlineSecondaryButtonStyle())
                    }
                }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 8)
                    .background(SumlineAppearance.sidebar)
                    .overlay(alignment: .top) {
                        Rectangle().fill(SumlineAppearance.hairline).frame(height: 1)
                    }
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
            guard let review, let window = NSApp.keyWindow else { return }
            let announcement = String(localized: "SumTools proposal: \(review.fixed) fixed, \(review.added) added, \(review.removed) removed. Press Tab to apply, Escape to discard.")
            NSAccessibility.post(element: window, notification: .announcementRequested, userInfo: [.announcement: announcement])
        }
        .focusedSceneValue(\.documentCommands, DocumentCommands(
            copyLineResult: {
                guard lines.indices.contains(caretLine), lines[caretLine].result != nil else { NSSound.beep(); return }
                copyResult(lines[caretLine])
            },
            copyAll: { copy(CalculationLine.clipboardText(for: lines, precision: precision)) }
        ))
        .onDisappear { dismissPrediction() }
        .onChange(of: text, initial: true) { inspected.text = text }
        .onChange(of: lines, initial: true) { inspected.lines = lines }
        .onChange(of: caretLine, initial: true) { inspected.caretLine = caretLine }
        // Here, inside the document view: applied around it from the workspace, the editor would be rebuilt on every update.
        // While a proposal waits, the column shows it, open or not.
        .inspector(isPresented: preview == nil ? $showsInspector : .constant(true)) {
            Group {
                if let preview, let review {
                    proposal(preview, review)
                } else {
                    InspectorView(document: inspected, onJump: { jump = EditorJump(line: $0) })
                }
            }
            .inspectorColumnWidth(inspectorWidth)
        }
    }

    /// A line's band: the 32 pt row its text sits in the middle of (line spacing hangs below the text, so it moves up by half).
    /// Always a full row: the last line's fragment has no spacing under it and would give a shorter band.
    /// The title's fragment also holds its caption and the gap below, so its band follows the title font instead.
    private func band(at index: Int) -> (y: CGFloat, height: CGFloat) {
        let frame = lineFrames[index]
        let spacing = SumlineAppearance.editorLineSpacing(for: fontSize)
        if index == 0, (review?.text ?? text).drop(while: \.isWhitespace).hasPrefix("#") {
            let title = SumlineAppearance.naturalLineHeight(of: SumlineAppearance.titleFont(size: fontSize))
            return (frame.minY - spacing / 2, title + spacing)
        }
        return (frame.minY - spacing / 2, SumlineAppearance.editorLineHeight(for: fontSize))
    }

    /// The caret's line: a surface band from just before the text across the results, and the logo's dash in the margin.
    private func activeLine(editorInset: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if preview == nil, lineFrames.indices.contains(caretLine) {
                let (y, height) = band(at: caretLine)
                UnevenRoundedRectangle(
                    topLeadingRadius: SumlineAppearance.Radius.medium,
                    bottomLeadingRadius: SumlineAppearance.Radius.medium
                )
                    .fill(SumlineAppearance.sidebar)
                    .frame(height: height)
                    .padding(.leading, editorInset - 9)
                    .offset(y: y)
                Capsule()
                    .fill(SumlineAppearance.mark)
                    .frame(width: min(18, editorInset - 9), height: 4)
                    .offset(x: max(4, editorInset - 29), y: y + height / 2 - 2)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A proposal's changed rows: a red band and `−` for removed lines, a lime band and `+` for new ones.
    private func reviewMarks(editorInset: CGFloat) -> some View {
        let changed = (review?.rows ?? []).indices.filter { review?.rows[$0].kind != .same && $0 < lineFrames.count }
        return ZStack(alignment: .topLeading) {
            ForEach(changed, id: \.self) { index in
                let removed = review?.rows[index].kind == .removed
                let (y, height) = band(at: index)
                Rectangle()
                    .fill((removed ? SumlineAppearance.error : SumlineAppearance.mark).opacity(0.08))
                    .frame(height: height)
                    .padding(.leading, editorInset - 9)
                    .offset(y: y)
                Text(removed ? "−" : "+")
                    .font(Font(SumlineAppearance.editorFont(size: fontSize, weight: .semibold) as CTFont))
                    .foregroundStyle(removed ? SumlineAppearance.error : SumlineAppearance.accent)
                    .frame(width: min(18, editorInset - 9), height: height)
                    .offset(x: max(4, editorInset - 29), y: y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func proposal(_ preview: SumToolsPreview, _ review: SumToolsReview) -> some View {
        let after = CalculatorEngine(rates: rates.current).evaluate(document: preview.text)
        let format = { (line: CalculationLine?) in
            line?.formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard)
        }
        let errors = { (lines: [CalculationLine]) in lines.filter { $0.message != nil }.count }
        return SumToolsProposalView(
            review: review,
            errorsSolved: max(0, errors(lines) - errors(after)),
            totalBefore: format(SumToolsReview.total(of: lines)),
            totalAfter: format(SumToolsReview.total(of: after)),
            onApply: { applyPreviewToken += 1 },
            onDiscard: { self.preview = nil }
        )
    }

    /// Soft tint behind lines with an error. The caret's line is left out so a half-typed `5 +` doesn't flash.
    private var errorLineHighlights: some View {
        let failing = displayedLines.filter { $0.message != nil && $0.id != caretLine && $0.id < lineFrames.count }
        return ZStack(alignment: .topLeading) {
            ForEach(failing) { line in
                let (y, height) = band(at: line.id)
                Rectangle()
                    .fill(SumlineAppearance.error.opacity(0.08))
                    .frame(height: height)
                    .offset(y: y)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .animation(animations ? .easeOut(duration: 0.2) : nil, value: failing.map(\.id))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The editor draws its section and total rules up to its edge; these carry them across the results.
    private var resultRules: some View {
        let sourceLines = (review?.text ?? text).components(separatedBy: .newlines)
        let natural = SumlineAppearance.naturalLineHeight(of: SumlineAppearance.sectionFont(size: fontSize))
        let ys: [CGFloat] = sourceLines.indices.compactMap { index in
            guard lineFrames.indices.contains(index) else { return nil }
            let line = sourceLines[index]
            if index > 0, line.trimmingCharacters(in: .whitespaces).hasPrefix("#") { return (lineFrames[index].minY + natural / 2).rounded() }
            if NoteVariables.isAggregate(line) { return band(at: index).y.rounded() }
            return nil
        }
        return ZStack(alignment: .topLeading) {
            ForEach(ys, id: \.self) { y in
                Rectangle().fill(SumlineAppearance.hairline).frame(height: 1).padding(.trailing, 18).offset(y: y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Under the title: the note's first tag, if any (`summary` is only the text's opening), and when it was last edited.
    private var titleCaption: String? {
        guard let note else { return nil }
        let date = note.modifiedAt
        let when = Calendar.current.isDateInToday(date) ? date.formatted(date: .omitted, time: .shortened) : date.formatted(.dateTime.month(.abbreviated).day())
        let edited = String(localized: "edited \(when)")
        return note.tags.first.map { "\($0) · \(edited)" } ?? edited
    }

    /// The note with a waiting proposal laid into it, as the editor shows it.
    private var review: SumToolsReview? {
        preview.map { SumToolsReview(from: text, to: $0.text) }
    }

    /// While a proposal is shown the results follow the editor's rows: removed lines keep their old result,
    /// the others show what Tab would give.
    private var displayedLines: [CalculationLine] {
        guard let preview, let review else { return lines }
        return review.lines(old: lines, new: CalculatorEngine(rates: rates.current).evaluate(document: preview.text))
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
        emptyNoteExamples.update(for: note?.id, isEmpty: text.isEmpty)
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

struct EmptyNoteExamples {
    static let examples: [String] = [
        String(localized: "5 km in miles"),
        String(localized: "20% of 340 EUR"),
        String(localized: "rate = 65 €/h"),
        String(localized: "today + 3 weeks")
    ]

    private var noteID: UUID?
    private var index: Int?
    private var nextIndex = 0

    var prompt: String? {
        guard let index else { return nil }
        return String(localized: "Type a calculation, like \(Self.examples[index])")
    }

    /// Keep the example stable until the selection moves to another note.
    mutating func update(for noteID: UUID?, isEmpty: Bool) {
        if self.noteID != noteID {
            self.noteID = noteID
            index = nil
        }
        guard noteID != nil, isEmpty, index == nil else { return }
        index = nextIndex
        nextIndex = (nextIndex + 1) % Self.examples.count
    }
}
