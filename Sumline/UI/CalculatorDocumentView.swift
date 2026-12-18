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
    /// The line SumTools is reading, lit by a lime band (sheet S3 · E).
    var scanningLine: Int? = nil
    /// Lines (from 0) SumTools points at, such as the results Tidy Up would have changed ("Show which"); cleared by the next edit.
    @Binding var markedLines: Set<Int>
    /// A SumTools tool is working: the editor stays readable but not editable (sheet S3 · E).
    var isLocked = false
    var onStopWork: () -> Void = {}
    /// Fix on the caret's error line: repairs that line alone, straight into review (sheet S2 · A).
    var onFixLine: (Int) -> Void = { _ in }
    /// The SumTools panel, as ⌘J opens it: the editor menu's "SumTools…" (sheet S2 · A).
    var onOpenSumTools: () -> Void = {}
    /// A Title & Tags suggestion, previewed where the title lives (sheet S4 · K).
    var titleProposal: SumlineNoteMetadata? = nil
    var onApplyTitle: () -> Void = {}
    var onDismissTitle: () -> Void = {}
    /// What the last Apply did, shown with Undo for a few seconds (sheet S4 · I).
    @State private var appliedSummary: String?
    /// The note as it was when the proposal appeared: Apply rewrites `text` before `finishApply` runs.
    @State private var textBeforeReview = ""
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
            GeometryReader { geometry in editorRow(geometry) }

            // The results column truncates long diagnostics; the caret's line shows its full text here.
            if errorBar, displayedLines.indices.contains(caretLine), let message = displayedLines[caretLine].message {
                VStack(alignment: .leading, spacing: 6) {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.callout)
                        .foregroundStyle(SumlineAppearance.error)
                        .accessibilityLabel("Error on line \(caretLine + 1): \(message)")
                        .accessibilityIdentifier("caretLineError")
                    // The same offer, and the same action, as the Fix chip: that line alone, straight into review.
                    if isFixable(line: caretLine) {
                        Button("Fix with SumTools") { onFixLine(caretLine) }
                            .buttonStyle(SumlineSecondaryButtonStyle())
                            .disabled(isLocked)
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
        .onChange(of: preview == nil, initial: true) { if preview != nil { textBeforeReview = text } }
        // Here, inside the document view: applied around it from the workspace, the editor would be rebuilt on every update.
        // While a proposal waits, the column shows it, open or not.
        .inspector(isPresented: $showsInspector) {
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

    /// The editor and the results column side by side, with the marks and offers that sit on top of them.
    @ViewBuilder
    private func editorRow(_ geometry: GeometryProxy) -> some View {
        let compact = geometry.size.width < 600
        let editorInset: CGFloat = compact ? 23 : 51
        let fontScale = max(1, fontSize / SumlineSettings.defaultFontSize)
        let resultShare = min(0.44, (compact ? 0.29 : 0.36) * fontScale)
        let resultsWidth = min(190 * fontScale, max(92, geometry.size.width * resultShare))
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
                onPreviewApplied: finishApply,
                onPreviewDiscarded: { preview = nil },
                isLocked: isLocked,
                onStopWork: onStopWork,
                canFixLine: { canFix(line: $0) },
                onFixLine: onFixLine,
                onOpenSumTools: onOpenSumTools,
                onTextChanged: { updatedText in
                    text = updatedText
                    if markedLines.isEmpty == false { markedLines = [] }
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
            .overlay(alignment: .topTrailing) { keepOrDrop }
            .accessibilityLabel("Calculation editor")

            ResultsColumnView(
                lines: displayedLines,
                lineFrames: lineFrames,
                onExplain: { line in onExplain(line, text, lines) },
                // Same path as the Fix chip and the error bar (SUM-040); the sheet stays for lines the chip cannot fix.
                onCorrect: { line in canFix(line: line.id) ? onFixLine(line.id) : onCorrect(line, text, lines) },
                copiedLine: copiedLine,
                onCopy: copyResult
            )
            .background(alignment: .topLeading) { resultRules }
            .frame(width: resultsWidth)
        }
        .background(alignment: .topLeading) {
            activeLine(editorInset: editorInset)
            reviewMarks(editorInset: editorInset)
            markedBands(editorInset: editorInset)
        }
        .onChange(of: markedLines) { announceMarkedLines() }
        .overlay(alignment: .topLeading) { fixChip(rowWidth: geometry.size.width, resultsWidth: resultsWidth) }
        .overlay(alignment: .bottom) { reviewBar }
        .overlay(alignment: .bottom) { appliedToast }
        .overlay(alignment: .topLeading) { titlePreview(editorInset: editorInset) }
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
            if let scanningLine, lineFrames.indices.contains(scanningLine) {
                let (y, height) = band(at: scanningLine)
                ScanBand(moves: reduceMotion == false && animations)
                    .frame(height: height)
                    .padding(.leading, editorInset - 9)
                    .offset(y: y)
                    .transition(.opacity)
            }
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

    /// The lines "Show which" marks: the review's outlined chip look, in the lime of `mark`.
    private func markedBands(editorInset: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(markedLines.sorted().filter { $0 < lineFrames.count }, id: \.self) { index in
                let (y, height) = band(at: index)
                RoundedRectangle(cornerRadius: 6)
                    .fill(SumlineAppearance.mark.opacity(0.12))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(SumlineAppearance.mark.opacity(0.45)))
                    .frame(height: height)
                    .padding(.leading, editorInset - 9)
                    .offset(y: y)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .animation(animations ? .easeOut(duration: 0.2) : nil, value: markedLines)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Brings the first marked line into view and says which lines are marked, since the marks are only drawn.
    private func announceMarkedLines() {
        guard let first = markedLines.min() else { return }
        jump = EditorJump(line: first)
        guard let window = NSApp.keyWindow else { return }
        let numbers = markedLines.sorted().map { String($0 + 1) }.joined(separator: ", ")
        let announcement = String(localized: "Tidy Up would have changed the results on lines \(numbers).")
        NSAccessibility.post(element: window, notification: .announcementRequested, userInfo: [.announcement: announcement])
    }

    /// A proposal's changed rows: a red band and `−` for removed lines, a lime band and `+` for new ones.
    /// The change under review is outlined, with a lime rule at its left edge (sheet S3 · F).
    private func reviewMarks(editorInset: CGFloat) -> some View {
        let changed = (review?.rows ?? []).indices.filter { review?.rows[$0].kind != .same && $0 < lineFrames.count }
        let focused = focusedRows
        return ZStack(alignment: .topLeading) {
            ForEach(changed, id: \.self) { index in
                let removed = review?.rows[index].kind == .removed
                let inFocus = removed == false && focused?.contains(index) == true
                let (y, height) = band(at: index)
                RoundedRectangle(cornerRadius: inFocus ? 6 : 0)
                    .fill((removed ? SumlineAppearance.error : SumlineAppearance.mark).opacity(inFocus ? 0.12 : 0.08))
                    .overlay {
                        if inFocus {
                            RoundedRectangle(cornerRadius: 6).strokeBorder(SumlineAppearance.mark.opacity(0.45))
                        }
                    }
                    .overlay(alignment: .leading) {
                        if removed == false { Rectangle().fill(SumlineAppearance.mark).frame(width: 2) }
                    }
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

    /// "3 changes", or "1 new line" when the proposal only adds lines (a request in words, sheet S4 · L).
    private func changesLabel(_ full: SumToolsReview) -> String {
        if full.fixed == 0, full.removed == 0, full.added > 0 {
            return full.added == 1 ? String(localized: "1 new line") : String(localized: "\(full.added) new lines")
        }
        let count = full.hunks.count
        return count == 1 ? String(localized: "1 change") : String(localized: "\(count) changes")
    }

    /// After Apply: the wave runs in the editor, and a toast says what changed, with Undo for six seconds.
    private func finishApply() {
        if let preview {
            let count = SumToolsReview(from: textBeforeReview, to: preview.text).hunks.count
            let total = SumToolsReview.total(of: CalculatorEngine(rates: rates.current).evaluate(document: preview.text))?
                .formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard)
            let changes = count == 1 ? String(localized: "1 change applied") : String(localized: "\(count) changes applied")
            let summary = total.map { String(localized: "\(changes) · total \($0)") } ?? changes
            withAnimation(.easeOut(duration: 0.2)) { appliedSummary = summary }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(6))
                if appliedSummary == summary { withAnimation(.easeOut(duration: 0.2)) { appliedSummary = nil } }
            }
        }
        preview = nil
    }

    @ViewBuilder
    private var appliedToast: some View {
        if let appliedSummary, preview == nil {
            HStack(spacing: 12) {
                Image("IconFix").resizable().frame(width: 16, height: 16).foregroundStyle(SumlineAppearance.accent)
                    .accessibilityHidden(true)
                Text(appliedSummary).font(.system(size: 12.5))
                Button {
                    NSApp.sendAction(Selector(("undo:")), to: nil, from: nil)
                    withAnimation(.easeOut(duration: 0.2)) { self.appliedSummary = nil }
                } label: {
                    HStack(spacing: 7) { Text("Undo"); Text("⌘Z").font(Font(SumlineAppearance.editorFont(size: 10.5) as CTFont)).foregroundStyle(SumlineAppearance.inkSecondary) }
                }
                .buttonStyle(SumToolsChipStyle(filled: false, large: true))
                .accessibilityLabel("Undo")
                .accessibilityIdentifier("undoSumTools")
            }
            .foregroundStyle(SumlineAppearance.ink)
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .frame(height: 40)
            .fixedSize()
            .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large))
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large).strokeBorder(SumlineAppearance.hairline))
            .shadow(color: .black.opacity(0.4), radius: 18, y: 14)
            .padding(.bottom, 14)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("sumToolsApplied")
        }
    }

    /// Title & Tags: the old title struck, the new one, its tags, and Apply / Dismiss, over the title row.
    @ViewBuilder
    private func titlePreview(editorInset: CGFloat) -> some View {
        if let titleProposal, let note {
            HStack(spacing: 10) {
                Image("IconTags").resizable().frame(width: 16, height: 16).foregroundStyle(SumlineAppearance.accent)
                    .accessibilityHidden(true)
                Text("\(Text(note.title).strikethrough().foregroundStyle(SumlineAppearance.inkTertiary))\(Text(" → "))\(Text(titleProposal.title).bold())")
                    .font(.system(size: 13))
                    .lineLimit(1)
                if titleProposal.tags.isEmpty == false {
                    Text(titleProposal.tags.map { "#\($0)" }.joined(separator: " "))
                        .font(Font(SumlineAppearance.editorFont(size: 11) as CTFont))
                        .foregroundStyle(SumlineAppearance.accent)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Button(action: onDismissTitle) {
                    HStack(spacing: 7) { Text("Dismiss"); Text("esc").font(Font(SumlineAppearance.editorFont(size: 10.5) as CTFont)).foregroundStyle(SumlineAppearance.inkSecondary) }
                }
                .buttonStyle(SumToolsChipStyle(filled: false, large: true))
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Dismiss")
                Button(action: onApplyTitle) {
                    HStack(spacing: 7) {
                        Text("Apply")
                        Text("⇥").font(Font(SumlineAppearance.editorFont(size: 10.5) as CTFont)).padding(.horizontal, 4)
                            .background(Color(nsColor: SumlineAppearance.graphite).opacity(0.14), in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small))
                    }
                }
                .buttonStyle(SumToolsChipStyle(filled: true, large: true))
                .keyboardShortcut(.tab, modifiers: [])
                .accessibilityLabel("Apply")
                .accessibilityIdentifier("applyTitle")
            }
            .foregroundStyle(SumlineAppearance.ink)
            .padding(.horizontal, 10)
            .frame(height: 40)
            .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(SumlineAppearance.hairline))
            .padding(.horizontal, max(8, editorInset - 14))
            .padding(.top, 20)
            .transition(.opacity.combined(with: .move(edge: .top)))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Title and tags suggestion")
            .accessibilityIdentifier("titleProposal")
        }
    }

    /// The rows of the change under review, in the editor's rows.
    private var focusedRows: Range<Int>? {
        guard let preview, let review else { return nil }
        let waiting = preview.pending(in: text)
        guard let position = waiting.firstIndex(of: preview.focus), review.hunks.indices.contains(position) else { return nil }
        return review.hunks[position]
    }

    private func decide(keep: Bool) {
        guard var current = preview else { return }
        let total = current.fullReview(of: text).hunks.count
        current.decide(current.focus, keep: keep, note: text)
        // Every change dropped: nothing is left to apply, so the review ends with the note as it was.
        preview = current.dropped.count == total ? nil : current
    }

    /// Fix is offered on a line that is an error of its own while no proposal is under review.
    /// The Fix chip, the error bar's button and the editor menu's "Fix This Line" all ask this one question.
    private func isFixable(line index: Int) -> Bool {
        preview == nil && lines.indices.contains(index) && lines[index].isRootError
    }

    /// Fixable, and no SumTools tool is working (the chip and the menu item are hidden meanwhile, the bar's button dims).
    private func canFix(line index: Int) -> Bool { isLocked == false && isFixable(line: index) }

    /// Where the Fix chip ends, counted from the editor row's right edge (sheet S2 · A).
    /// The board sets the chip at `right: 150px` of an error row that sits 6 px inside a 640 px window, so its right edge
    /// is 156 pt from the window's right edge whatever the message says: that is the anchor. Two things can move it left,
    /// never right: the message, whose own start (the column's inner padding, the message and its warning icon) plus
    /// `Self.fixChipGap` must stay clear of the chip; and the results column, which the chip never enters.
    /// The anchor wins for a message of about 125 pt or less (the board's own is 11 px and short; the app sets messages at
    /// 0.85 × the editor size, with an icon), so at the board's 640 pt window the chip lands where the board puts it.
    private func fixChipDistance(message: String, resultsWidth: CGFloat) -> CGFloat {
        let font = NSFont.systemFont(ofSize: fontSize * 0.85)
        let icon = fontSize * 0.85 + 10
        let messageWidth = ceil((message as NSString).size(withAttributes: [.font: font]).width) + icon
        let clearOfMessage = 18 + messageWidth + Self.fixChipGap
        return min(max(Self.fixChipAnchor, clearOfMessage), resultsWidth + 12)
    }

    /// 150 px of `right` plus the row's 6 px of container padding on the board.
    private static let fixChipAnchor: CGFloat = 156
    /// The least air between the chip and the message; the board has 31 pt at its own message, so it never decides there.
    private static let fixChipGap: CGFloat = 12

    /// The caret's line is an error of its own: Fix, with its key, left of the results column (sheet S2 · A).
    @ViewBuilder
    private func fixChip(rowWidth: CGFloat, resultsWidth: CGFloat) -> some View {
        if canFix(line: caretLine), lineFrames.indices.contains(caretLine) {
            let (y, height) = band(at: caretLine)
            let distance = fixChipDistance(message: lines[caretLine].message ?? "", resultsWidth: resultsWidth)
            Button { onFixLine(caretLine) } label: {
                HStack(spacing: 5) {
                    Image("IconFix").resizable().frame(width: 12, height: 12)
                    Text("Fix")
                    Text("⌘↩")
                        .font(Font(SumlineAppearance.editorFont(size: 10.5) as CTFont))
                        .foregroundStyle(SumlineAppearance.inkSecondary)
                        .padding(.horizontal, 5)
                        .frame(height: 18)
                        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small).strokeBorder(SumlineAppearance.hairline))
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(SumToolsChipStyle(filled: false, tinted: true))
            .keyboardShortcut(.return, modifiers: .command)
            .accessibilityLabel("Fix line \(caretLine + 1) with SumTools")
            .accessibilityIdentifier("fixLine")
            .help("Fix this line (⌘↩)")
            .fixedSize()
            .frame(width: max(0, rowWidth - distance), height: 22, alignment: .trailing)
            .offset(y: y + (height - 22) / 2)
            .transition(.opacity)
        }
    }

    /// Keep and Drop beside the change under review, at the editor's right edge.
    @ViewBuilder
    private var keepOrDrop: some View {
        if let rows = focusedRows, let last = rows.last(where: { review?.rows[$0].kind == .added }), lineFrames.indices.contains(last) {
            let (y, height) = band(at: last)
            HStack(spacing: 4) {
                Button("Keep") { decide(keep: true) }
                    .buttonStyle(SumToolsChipStyle(filled: true))
                    .accessibilityIdentifier("keepChange")
                Button("Drop") { decide(keep: false) }
                    .buttonStyle(SumToolsChipStyle(filled: false))
                    .accessibilityIdentifier("dropChange")
            }
            .padding(.trailing, 8)
            .offset(y: y + (height - 22) / 2)
            .transition(.opacity)
        }
    }

    /// The review in one line under the note: how many changes, which one is shown, the totals, and the way out.
    @ViewBuilder
    private var reviewBar: some View {
        if let preview {
            let full = preview.fullReview(of: text)
            let count = full.hunks.count
            let position = (full.hunks.indices.firstIndex(of: preview.focus) ?? 0) + 1
            let waiting = preview.pending(in: text)
            let engine = CalculatorEngine(rates: rates.current)
            let format = { (line: CalculationLine?) in
                line?.formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard) ?? "—"
            }
            HStack(spacing: 12) {
                Circle().fill(SumlineAppearance.mark).frame(width: 7, height: 7)
                Text(changesLabel(full))
                    .font(.system(size: 12.5, weight: .semibold))
                HStack(spacing: 4) {
                    Button { self.preview?.step(-1, note: text) } label: { Text("‹") }
                        .keyboardShortcut(.upArrow, modifiers: .option)
                        .accessibilityLabel("Previous change")
                    Text(waiting.isEmpty ? "—" : "\(position) of \(count)")
                        .font(Font(SumlineAppearance.editorFont(size: 12) as CTFont))
                    Button { self.preview?.step(1, note: text) } label: { Text("›") }
                        .keyboardShortcut(.downArrow, modifiers: .option)
                        .accessibilityLabel("Next change")
                }
                .buttonStyle(.plain)
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .disabled(waiting.count < 2)
                Rectangle().fill(SumlineAppearance.hairline).frame(width: 1, height: 20)
                Text("total \(format(SumToolsReview.total(of: lines))) → \(Text(format(SumToolsReview.total(of: engine.evaluate(document: preview.text)))).foregroundStyle(SumlineAppearance.accent))")
                    .font(Font(SumlineAppearance.editorFont(size: 12) as CTFont))
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                Button { self.preview = nil } label: {
                    HStack(spacing: 7) { Text("Discard"); Text("esc").font(Font(SumlineAppearance.editorFont(size: 10.5) as CTFont)).foregroundStyle(SumlineAppearance.inkSecondary) }
                }
                .buttonStyle(SumToolsChipStyle(filled: false, large: true))
                .accessibilityLabel("Discard")
                .accessibilityHint("Or press Escape in the note")
                .accessibilityIdentifier("discardProposal")
                Button { applyPreviewToken += 1 } label: {
                    HStack(spacing: 7) {
                        Text("Apply all")
                        Text("⇥")
                            .font(Font(SumlineAppearance.editorFont(size: 10.5) as CTFont))
                            .padding(.horizontal, 4)
                            .background(Color(nsColor: SumlineAppearance.graphite).opacity(0.14), in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small))
                    }
                }
                .buttonStyle(SumToolsChipStyle(filled: true, large: true))
                .accessibilityLabel("Apply all")
                .accessibilityHint("Or press Tab in the note")
                .accessibilityIdentifier("applyProposal")
            }
            .foregroundStyle(SumlineAppearance.ink)
            .padding(.leading, 14)
            .padding(.trailing, 8)
            .frame(height: 44)
            .fixedSize()
            .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large))
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large).strokeBorder(SumlineAppearance.hairline))
            .shadow(color: .black.opacity(0.4), radius: 18, y: 14)
            .padding(.bottom, 14)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
            .accessibilityElement(children: .contain)
            .accessibilityLabel("SumTools review")
            .accessibilityIdentifier("sumToolsReviewBar")
        }
    }

    private func proposal(_ preview: SumToolsPreview, _ review: SumToolsReview) -> some View {
        let after = CalculatorEngine(rates: rates.current).evaluate(document: preview.text)
        let format = { (line: CalculationLine?) in
            line?.formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard)
        }
        let dependents = { (lines: [CalculationLine]) in lines.filter { $0.message?.hasPrefix("Depends on") == true }.count }
        return SumToolsProposalView(
            review: preview.fullReview(of: text),
            linesHealed: max(0, dependents(lines) - dependents(after)),
            errorsLeft: after.filter { $0.message != nil }.count,
            totalBefore: format(SumToolsReview.total(of: lines)),
            totalAfter: format(SumToolsReview.total(of: after))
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
        preview.map { $0.review(of: text) }
    }

    /// While a proposal is shown the results follow the editor's rows: removed lines keep their old result,
    /// the others show what Tab would give.
    private var displayedLines: [CalculationLine] {
        guard let preview, let review else { return lines }
        // Removed rows keep the result they have in the compared text: the note, or the note with the kept changes in.
        let old = preview.base.map { CalculatorEngine(rates: rates.current).evaluate(document: $0) } ?? lines
        return review.lines(old: old, new: CalculatorEngine(rates: rates.current).evaluate(document: preview.text))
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


/// The band over the line SumTools is reading: lime fading to the right, with a soft light sweeping across it.
private struct ScanBand: View {
    let moves: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
            .fill(LinearGradient(colors: [SumlineAppearance.selection.opacity(0.16), SumlineAppearance.selection.opacity(0.02)],
                                 startPoint: .leading, endPoint: UnitPoint(x: 0.7, y: 0.5)))
            .overlay {
                if moves {
                    PhaseAnimator([false, true]) { lit in
                        GeometryReader { proxy in
                            LinearGradient(colors: [.clear, SumlineAppearance.selection.opacity(0.14), .clear], startPoint: .leading, endPoint: .trailing)
                                .frame(width: proxy.size.width * 0.35)
                                .offset(x: lit ? proxy.size.width : -proxy.size.width * 0.35)
                        }
                    } animation: { lit in lit ? .easeInOut(duration: 1.1) : nil }
                    .clipShape(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
