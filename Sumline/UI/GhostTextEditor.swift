import AppKit
import SwiftUI

struct GhostTextEditor: NSViewRepresentable {
    @Binding var text: String
    var emptyNotePrompt: String?
    var ghostText: String?
    /// The ghost is a rewrite of the caret's line, shown after it as `→ …`; Tab replaces the line.
    var ghostReplacesLine = false
    var fontSize: CGFloat = NSFont.systemFontSize
    /// Pause after typing before asking for a suggestion (Settings › AI).
    var suggestionDelay: Double = SumlineSettings.defaultSuggestionDelay
    var animatesGhost = true
    /// A SumTools rewrite shown read-only, its changed characters tinted, until Tab applies it or Esc discards it.
    var preview: SumToolsPreview?
    /// Incremented by the SumTools popover's Apply button.
    var applyPreviewToken = 0
    var onPreviewApplied: () -> Void = {}
    var onPreviewDiscarded: () -> Void = {}
    /// A SumTools tool is working: the note stays readable and selectable but cannot be edited (sheet S3 · E). Esc stops it.
    var isLocked = false
    var onStopWork: () -> Void = {}
    /// The editor menu's SumTools rows (sheet S2 · A): whether Fix applies to a line (from 0), Fix on it, and the panel.
    var canFixLine: (Int) -> Bool = { _ in false }
    var onFixLine: (Int) -> Void = { _ in }
    var onOpenSumTools: () -> Void = {}
    let onTextChanged: (String) -> Void
    let onEligiblePause: (String) -> Void
    let onGhostDismissed: () -> Void
    /// Frame of each logical line, in the scroll view's visible coordinates (y = 0 is the top edge).
    var onLineFramesChange: ([CGRect]) -> Void = { _ in }
    /// Index of the logical line holding the insertion point.
    var onCaretLineChange: (Int) -> Void = { _ in }
    /// A request to put the caret at the start of a line (from the inspector); each new value moves it once.
    var jump: EditorJump?
    var horizontalInset: CGFloat = 51
    /// Under the note's title: its summary and when it was edited.
    var titleCaption: String?
    var showsSectionNumbers = true
    var errorRanges: [NSRange] = []
    /// The inspector's variable: its uses get a lime tint.
    var highlightedVariable: String?
    var manualHighlights: [NoteHighlight] = []
    var onHighlightsChange: ([NoteHighlight]) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true

        let textView = PredictiveTextView()
        textView.textContainer?.replaceLayoutManager(EditorSelectionLayoutManager())
        textView.selectedTextAttributes = [
            .backgroundColor: SumlineAppearance.editorSelectionFillColor,
            .foregroundColor: SumlineAppearance.editorSelectionInkColor,
        ]
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: horizontalInset, height: 26)
        textView.baseFontSize = fontSize
        textView.textColor = SumlineAppearance.inkColor
        textView.insertionPointColor = SumlineAppearance.cursorColor
        textView.setAccessibilityLabel(String(localized: "Calculation editor"))
        textView.setAccessibilityIdentifier("Calculation editor")
        textView.emptyNotePrompt = emptyNotePrompt
        context.coordinator.isApplyingExternalText = true
        textView.setContent(text)
        context.coordinator.isApplyingExternalText = false
        context.coordinator.textView = textView
        textView.onAcceptGhost = { [weak coordinator = context.coordinator] in coordinator?.acceptGhost() }
        textView.onDismissGhost = { [weak coordinator = context.coordinator] in coordinator?.dismissGhost() }
        textView.onApplyPreview = { [weak coordinator = context.coordinator] in coordinator?.applyPreview() }
        textView.onDiscardPreview = { [weak coordinator = context.coordinator] in coordinator?.parent.onPreviewDiscarded() }
        textView.onStopWork = { [weak coordinator = context.coordinator] in coordinator?.parent.onStopWork() }
        textView.canFixLine = { [weak coordinator = context.coordinator] in coordinator?.parent.canFixLine($0) ?? false }
        textView.onFixLine = { [weak coordinator = context.coordinator] in coordinator?.parent.onFixLine($0) }
        textView.onOpenSumTools = { [weak coordinator = context.coordinator] in coordinator?.parent.onOpenSumTools() }
        textView.onHighlightsChange = { [weak coordinator = context.coordinator] in coordinator?.parent.onHighlightsChange($0) }
        scrollView.documentView = textView
        scrollView.contentView.postsBoundsChangedNotifications = true
        context.coordinator.observeLayout(of: scrollView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? PredictiveTextView else { return }
        let coordinator = context.coordinator
        textView.emptyNotePrompt = emptyNotePrompt
        textView.errorRanges = errorRanges
        textView.isLocked = isLocked
        if textView.textContainerInset.width != horizontalInset {
            textView.textContainerInset = NSSize(width: horizontalInset, height: textView.textContainerInset.height)
        }
        if let preview, preview != coordinator.appliedPreview {
            textView.manualHighlights = []
            textView.refreshHighlights(for: nil)
            let review = preview.review(of: text)
            let removed = review.removedRanges
            if textView.isEditable || textView.string != review.text || textView.removedPreviewRanges != removed {
                coordinator.isApplyingExternalText = true
                textView.removedPreviewRanges = removed
                textView.isEditable = false
                textView.setContent(review.text)
                coordinator.isApplyingExternalText = false
            }
            textView.ghostText = nil
            if applyPreviewToken != coordinator.appliedToken {
                coordinator.appliedToken = applyPreviewToken
                // After this update: SwiftUI drops state changes made during one, so the note would keep its old text.
                Task { @MainActor in coordinator.applyPreview() }
            }
            coordinator.reportLineFrames()
            return
        }
        coordinator.appliedToken = applyPreviewToken
        if preview == nil { coordinator.appliedPreview = nil }
        if textView.isEditable == false {
            // The preview was discarded: back to the note as it is.
            coordinator.isApplyingExternalText = true
            textView.removedPreviewRanges = nil
            textView.isEditable = true
            textView.setContent(text)
            coordinator.isApplyingExternalText = false
        }
        if textView.baseFontSize != fontSize {
            textView.baseFontSize = fontSize
            let selection = textView.selectedRange()
            context.coordinator.isApplyingExternalText = true
            textView.setContent(textView.string)
            textView.setSelectedRange(selection)
            context.coordinator.isApplyingExternalText = false
        }
        if textView.string != text {
            let selection = textView.selectedRange()
            context.coordinator.isApplyingExternalText = true
            textView.setContent(text)
            let length = (text as NSString).length
            let location = min(selection.location, length)
            let selectedLength = min(selection.length, length - location)
            textView.setSelectedRange(NSRange(location: location, length: selectedLength))
            context.coordinator.isApplyingExternalText = false
        }
        textView.ghostReplacesLine = ghostReplacesLine
        textView.animatesGhost = animatesGhost
        textView.ghostText = ghostText
        textView.titleCaption = titleCaption
        if textView.showsSectionNumbers != showsSectionNumbers {
            textView.showsSectionNumbers = showsSectionNumbers
            textView.styleHeadings()
        }
        textView.manualHighlights = manualHighlights
        textView.refreshHighlights(for: highlightedVariable)
        if let jump, jump != coordinator.lastJump {
            coordinator.lastJump = jump
            let lines = textView.string.components(separatedBy: .newlines)
            let start = lines.prefix(min(jump.line, lines.count)).reduce(0) { $0 + ($1 as NSString).length + 1 }
            let location = min(start, (textView.string as NSString).length)
            textView.setSelectedRange(NSRange(location: location, length: 0))
            textView.scrollRangeToVisible(NSRange(location: location, length: 0))
            textView.window?.makeFirstResponder(textView)
        }
        context.coordinator.reportLineFrames()
    }

    /// One rect per logical line, matching `CalculatorEngine.evaluate`'s split; a wrapped line reports its first visual row.
    static func lineFrames(of textView: NSTextView) -> [CGRect] {
        guard let layoutManager = textView.layoutManager, let container = textView.textContainer else { return [] }
        layoutManager.ensureLayout(for: container)
        let text = textView.string as NSString
        let origin = textView.textContainerOrigin
        var frames: [CGRect] = []
        var location = 0
        while location < text.length {
            let lineRange = text.lineRange(for: NSRange(location: location, length: 0))
            let glyph = layoutManager.glyphIndexForCharacter(at: lineRange.location)
            frames.append(layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil).offsetBy(dx: origin.x, dy: origin.y))
            location = NSMaxRange(lineRange)
        }
        // The engine also counts the empty line after a trailing newline (and an empty document as one line).
        if text.length == 0 || CharacterSet.newlines.contains(UnicodeScalar(text.character(at: text.length - 1)) ?? " ") {
            let extra = layoutManager.extraLineFragmentRect
            let fallback = frames.last.map { $0.offsetBy(dx: 0, dy: $0.height) } ?? CGRect(origin: origin, size: CGSize(width: 0, height: 22))
            frames.append(extra.isEmpty ? fallback : extra.offsetBy(dx: origin.x, dy: origin.y))
        }
        return frames
    }

    /// The names the lines of `range` define, to tell whether an edit changes how later lines are colored.
    static func definitions(in range: NSRange, of text: NSString) -> SyntaxScope {
        var scope = SyntaxScope()
        text.enumerateSubstrings(in: range, options: [.byLines, .substringNotRequired]) { _, lineRange, _, _ in
            scope.define(from: text.substring(with: lineRange))
        }
        return scope
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        coordinator.cancelPendingPrediction()
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: GhostTextEditor
        fileprivate weak var textView: PredictiveTextView?
        fileprivate var isApplyingExternalText = false
        private var pauseTask: Task<Void, Never>?
        private weak var scrollView: NSScrollView?
        private var reportedFrames: [CGRect] = []
        private var layoutObservers: [NSObjectProtocol] = []
        fileprivate var appliedToken = 0
        /// The edit in flight is one typed letter, digit or `_`: the only kind that opens the completion list.
        private var isTypingWordCharacter = false
        /// The edit in flight: where its new text sits, and which names the replaced lines defined (to know if later lines recolor).
        private var pendingEdit: (range: NSRange, definitionsBefore: SyntaxScope)?
        /// The preview just applied, so a late update that still carries it doesn't show it again.
        fileprivate var appliedPreview: SumToolsPreview?
        fileprivate var lastJump: EditorJump?

        deinit { layoutObservers.forEach(NotificationCenter.default.removeObserver) }

        fileprivate func observeLayout(of scrollView: NSScrollView) {
            self.scrollView = scrollView
            let center = NotificationCenter.default
            for (name, object) in [(NSView.boundsDidChangeNotification, scrollView.contentView as NSView),
                                   (NSView.frameDidChangeNotification, scrollView.documentView ?? scrollView)] {
                layoutObservers.append(center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.reportLineFrames() }
                })
            }
        }

        /// Deferred so SwiftUI state is never mutated during `updateNSView`.
        private var reportPending = false

        func reportLineFrames() {
            // Coalesced: a sidebar animation fires a frame-change per frame, and each report relays out the whole text.
            guard reportPending == false else { return }
            reportPending = true
            Task { @MainActor [weak self] in
                self?.reportPending = false
                guard let self, let scrollView = self.scrollView,
                      let textView = scrollView.documentView as? NSTextView else { return }
                let scrollY = scrollView.contentView.bounds.origin.y
                let frames = GhostTextEditor.lineFrames(of: textView).map { $0.offsetBy(dx: 0, dy: -scrollY) }
                guard frames != self.reportedFrames else { return }
                self.reportedFrames = frames
                self.parent.onLineFramesChange(frames)
            }
        }

        init(_ parent: GhostTextEditor) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? PredictiveTextView else { return }
            guard isApplyingExternalText == false else { return }
            if let edit = pendingEdit {
                let text = textView.string as NSString
                let range = NSRange(location: min(edit.range.location, text.length), length: min(edit.range.length, text.length - min(edit.range.location, text.length)))
                let after = GhostTextEditor.definitions(in: text.paragraphRange(for: range), of: text)
                textView.styleHeadings(dirty: range, definitionsChanged: after != edit.definitionsBefore)
            } else {
                textView.styleHeadings()
            }
            pendingEdit = nil
            parent.onTextChanged(textView.string)
            reportLineFrames()
            textView.ghostText = nil
            if isTypingWordCharacter, SumlineSettings.isCompletionListOn, textView.hasCompletions {
                // The list and the gray suggestion are exclusive: while the word has completions, only the list shows.
                cancelPendingPrediction()
                DispatchQueue.main.async { [weak textView] in textView?.showCompletions() }
            } else {
                textView.hideCompletions()
                schedulePrediction(for: textView)
            }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? PredictiveTextView else { return }
            let caret = min(textView.selectedRange().location, (textView.string as NSString).length)
            let line = (textView.string as NSString).substring(to: caret).components(separatedBy: .newlines).count - 1
            Task { @MainActor [weak self] in self?.parent.onCaretLineChange(line) }
            guard isApplyingExternalText == false else { return }
            textView.ghostText = nil
            parent.onGhostDismissed()
            cancelPendingPrediction()
            guard textView.isEligibleForPrediction else { return }
            schedulePrediction(for: textView)
        }

        func textView(_ textView: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?) -> Bool {
            guard let predictive = textView as? PredictiveTextView else { return true }
            let old = textView.string as NSString
            if affectedCharRange.location <= old.length, NSMaxRange(affectedCharRange) <= old.length {
                pendingEdit = (NSRange(location: affectedCharRange.location, length: (replacementString as NSString?)?.length ?? 0),
                               GhostTextEditor.definitions(in: old.paragraphRange(for: affectedCharRange), of: old))
            } else {
                pendingEdit = nil
            }
            isTypingWordCharacter = replacementString.map { $0.count == 1 && ($0.first!.isLetter || $0.first!.isNumber || $0 == "_") } ?? false
            predictive.ghostText = nil
            parent.onGhostDismissed()
            cancelPendingPrediction()
            return true
        }

        func acceptGhost() {
            guard let view = textView, let ghost = view.ghostText, view.isEligibleForPrediction else { return }
            view.ghostText = nil
            let target = view.ghostReplacesLine ? view.caretLineRange : view.selectedRange()
            view.insertText(ghost, replacementRange: target)
        }

        /// One undoable edit (⌘Z restores the note), then the wave runs on the changed characters.
        func applyPreview() {
            guard let view = textView, let preview = parent.preview else { return }
            appliedPreview = preview
            let changed = TextDiff.changedRanges(from: parent.text, to: preview.text)
            isApplyingExternalText = true
            view.removedPreviewRanges = nil
            view.isEditable = true
            view.setContent(parent.text)
            isApplyingExternalText = false
            view.insertText(preview.text, replacementRange: NSRange(location: 0, length: (view.string as NSString).length))
            view.undoManager?.setActionName("SumTools")
            view.wave.play(ranges: changed)
            parent.onPreviewApplied()
        }

        func dismissGhost() {
            cancelPendingPrediction()
            parent.onGhostDismissed()
        }

        func cancelPendingPrediction() {
            pauseTask?.cancel()
            pauseTask = nil
        }

        private func schedulePrediction(for textView: PredictiveTextView) {
            cancelPendingPrediction()
            guard textView.isEligibleForPrediction, SumlineSettings.isCompletionListOn == false || textView.hasCompletions == false else { return }
            let document = textView.string
            pauseTask = Task { @MainActor [weak self, weak textView] in
                do {
                    try await Task.sleep(for: .seconds(self?.parent.suggestionDelay ?? SumlineSettings.defaultSuggestionDelay))
                    guard Task.isCancelled == false,
                          let self,
                          let textView,
                          textView.string == document,
                          textView.isEligibleForPrediction else { return }
                    self.parent.onEligiblePause(document)
                } catch is CancellationError {
                } catch { }
            }
        }
    }
}

/// Only the selection background changes shape. AppKit still lays it out and draws the selected text.
private final class EditorSelectionLayoutManager: NSLayoutManager {
    private var drawingOrigin = NSPoint.zero
    private var drawingLines: [NSRect] = []

    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        let previousOrigin = drawingOrigin
        let previousLines = drawingLines
        drawingOrigin = origin
        drawingLines = []
        defer {
            drawingOrigin = previousOrigin
            drawingLines = previousLines
        }
        if let view = textContainers.first?.textView as? PredictiveTextView,
           !view.manualHighlights.isEmpty || view.selectedRanges.contains(where: { $0.rangeValue.length > 0 }) {
            enumerateLineFragments(forGlyphRange: glyphsToShow) { [self] line, _, _, _, _ in
                drawingLines.append(line.offsetBy(dx: origin.x, dy: origin.y))
            }
        }
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
    }

    override func fillBackgroundRectArray(
        _ rectArray: UnsafePointer<NSRect>, count rectCount: Int, forCharacterRange range: NSRange, color: NSColor
    ) {
        guard let container = textContainers.first,
              matches(color, SumlineAppearance.editorSelectionFillColor) else {
            // The inspector's tint belongs to the occurrence, so let an actual selection take its place.
            if range.location != NSNotFound, matches(color, SumlineAppearance.inspectedVariableFillColor),
               textContainers.first?.textView?.selectedRanges.contains(where: {
                   NSIntersectionRange(range, $0.rangeValue).length > 0
               }) == true {
                return
            }
            guard let container = textContainers.first,
                  matches(color, SumlineAppearance.inspectedVariableFillColor) || matches(color, SumlineAppearance.manualHighlightColor) else {
                super.fillBackgroundRectArray(rectArray, count: rectCount, forCharacterRange: range, color: color)
                return
            }
            // A chip around the text, not the full line fragment AppKit hands over.
            for rect in UnsafeBufferPointer(start: rectArray, count: rectCount) where !rect.isEmpty {
                drawSelection(in: rect, container: container, radius: SumlineAppearance.Radius.small,
                              outline: matches(color, SumlineAppearance.manualHighlightColor) ? SumlineAppearance.manualHighlightOutlineColor : nil)
            }
            return
        }

        for rect in UnsafeBufferPointer(start: rectArray, count: rectCount) where !rect.isEmpty {
            // AppKit can batch several fully selected lines into one tall rectangle.
            let slices = drawingLines.compactMap { line -> NSRect? in
                let top = max(rect.minY, line.minY)
                let bottom = min(rect.maxY, line.maxY)
                guard top < bottom else { return nil }
                return NSRect(x: rect.minX, y: top, width: rect.width, height: bottom - top)
            }
            for slice in slices.isEmpty ? [rect] : slices {
                drawSelection(in: slice, container: container)
            }
        }
    }

    private func drawSelection(in rect: NSRect, container: NSTextContainer, radius fixedRadius: CGFloat? = nil, outline: NSColor? = nil) {
        let font = selectionFont(for: rect, in: container)
        let padding = min(7, font.pointSize / 4)
        let height = min(rect.height, defaultLineHeight(for: font) + 6)
        let left = max(drawingOrigin.x, rect.minX - padding)
        let point = NSPoint(x: rect.midX - drawingOrigin.x, y: rect.minY - drawingOrigin.y + 1)
        let glyph = glyphIndex(for: point, in: container)
        let midpoint: CGFloat
        if glyph < numberOfGlyphs {
            let fragment = lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            let baseline = fragment.minY + location(forGlyphAt: glyph).y + drawingOrigin.y
            midpoint = baseline - (font.ascender + font.descender) / 2
        } else {
            midpoint = rect.midY
        }
        let top = max(drawingOrigin.y, midpoint - height / 2)
        let highlight = NSRect(x: left, y: top, width: rect.maxX + padding - left, height: height)
        let radius = min(fixedRadius ?? SumlineAppearance.Radius.medium, highlight.height / 2)
        NSBezierPath(roundedRect: highlight, xRadius: radius, yRadius: radius).fill()
        if let outline {
            // A 1 pt line inside the chip's edge, as on the defined variable in sheet R02.
            NSGraphicsContext.saveGraphicsState()
            outline.setStroke()
            let path = NSBezierPath(roundedRect: highlight.insetBy(dx: 0.5, dy: 0.5), xRadius: radius - 0.5, yRadius: radius - 0.5)
            path.lineWidth = 1
            path.stroke()
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    private func matches(_ color: NSColor, _ role: NSColor) -> Bool {
        if color == role { return true }
        guard let resolved = color.usingColorSpace(.sRGB) else { return false }
        return resolved == role.usingColorSpace(.sRGB)
    }

    private func selectionFont(for rect: NSRect, in container: NSTextContainer) -> NSFont {
        let point = NSPoint(x: rect.midX - drawingOrigin.x, y: rect.minY - drawingOrigin.y + 1)
        let glyph = glyphIndex(for: point, in: container)
        if glyph < numberOfGlyphs, let textStorage {
            let character = characterIndexForGlyph(at: glyph)
            if character < textStorage.length,
               let font = textStorage.attribute(.font, at: character, effectiveRange: nil) as? NSFont,
               font.pointSize >= 4 {
                return font
            }
        }
        let baseSize = (container.textView as? PredictiveTextView)?.baseFontSize ?? CGFloat(SumlineSettings.defaultFontSize)
        return SumlineAppearance.editorFont(size: baseSize)
    }
}

final class PredictiveTextView: NSTextView {
    var manualHighlights: [NoteHighlight] = []
    var onHighlightsChange: (([NoteHighlight]) -> Void)?

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event)
        if isEditable, !string.isEmpty {
            let item = NSMenuItem(title: String(localized: "Highlight"),
                                  action: #selector(toggleManualHighlight(_:)), keyEquivalent: "")
            item.target = self
            menu?.addItem(.separator())
            menu?.addItem(item)
        }
        // Sheet R16: the system menu, redrawn. Its items keep their own actions, so Look Up, Translate, Share and the
        // spelling and speech submenus behave as before; only the drawing is Sumline's.
        guard let menu, let window else { return menu }
        menu.update()
        var items = Self.sumlineItems(from: menu, target: self)
        // Sheet S2 · A: SumTools first. Fix This Line only on the line under the pointer, and only when it is an error of
        // its own and nothing is working or under review (the Fix chip's rule, asked of the document view).
        var sumTools: [SumlineMenuItem] = []
        let clicked = lineIndex(at: event)
        if isEditable, isLocked == false, canFixLine?(clicked) == true {
            sumTools.append(.button(String(localized: "Fix This Line"), icon: "IconFix", key: "⌘↩") { [weak self] in
                self?.window?.makeKey()
                self?.onFixLine?(clicked)
            })
        }
        sumTools.append(.button(String(localized: "SumTools…"), icon: "SumTools", key: "⌘J") { [weak self] in
            self?.window?.makeKey()
            self?.onOpenSumTools?()
        })
        items.insert(contentsOf: sumTools + [.separator], at: 0)
        // AppKit adds Writing Tools and Services only when it pops the menu up itself; `menu(for:)` hands back the menu
        // without them, and this one is drawn by Sumline, so they are added here.
        if let services = Self.servicesRow(target: self) {
            items.insert(services, at: items.lastIndex(where: \.isSeparator) ?? items.endIndex)
        }
        if isEditable, string.isEmpty == false, writingToolsBehavior != .none, NSWritingToolsCoordinator.isWritingToolsAvailable {
            items.insert(.button(String(localized: "Writing Tools")) { [weak self] in
                self?.window?.makeKey()
                self?.showWritingTools(nil)
            }, at: 0)
            items.insert(.separator, at: 1)
        }
        SumlineMenuPanel.show(items, at: window.convertPoint(toScreen: event.locationInWindow), over: window)
        return nil
    }

    /// The line (from 0) under the pointer, counted as the caret's line is: by line breaks before the character.
    private func lineIndex(at event: NSEvent) -> Int {
        let nsString = string as NSString
        let index = min(characterIndexForInsertion(at: convert(event.locationInWindow, from: nil)), nsString.length)
        return nsString.substring(to: index).components(separatedBy: .newlines).count - 1
    }

    private static func sumlineItems(from menu: NSMenu, target: NSTextView) -> [SumlineMenuItem] {
        var result: [SumlineMenuItem] = []
        for item in menu.items where item.isHidden == false {
            if item.isSeparatorItem {
                if result.isEmpty == false, result.last?.isSeparator == false { result.append(.separator) }
                continue
            }
            let children = item.submenu.map { sub -> [SumlineMenuItem] in sub.update(); return sumlineItems(from: sub, target: target) } ?? []
            var row = SumlineMenuItem(title: item.title, icon: icon(for: item.title), key: key(for: item.title),
                                      disabled: item.isEnabled == false, checked: item.state == .on, children: children)
            if children.isEmpty, let action = item.action {
                // The item is held here: AppKit releases the system menu as soon as menu(for:) returns.
                row.action = { [weak target] in
                    guard let target else { return }
                    target.window?.makeKey()
                    NSApp.sendAction(action, to: item.target ?? target, from: item)
                }
            }
            result.append(row)
        }
        if result.last?.isSeparator == true { result.removeLast() }
        return result
    }

    /// The Services submenu: the services that take the selection, as AppKit validates them for this text view.
    private static func servicesRow(target: NSTextView) -> SumlineMenuItem? {
        guard let services = NSApp.servicesMenu else { return nil }
        services.update()
        let children = sumlineItems(from: services, target: target)
        return children.isEmpty ? nil : .submenu(String(localized: "Services"), children)
    }

    private static func icon(for title: String) -> String? {
        let icons: [(String, String)] = [("Look Up", "MenuLookUp"), ("Translate", "MenuTranslate"), ("Cut", "MenuCut"),
            ("Copy", "MenuCopy"), ("Paste and Match Style", "MenuPasteAndMatch"), ("Paste", "MenuPaste"), ("Share…", "MenuShare"),
            ("Font", "MenuFont"), ("Spelling and Grammar", "MenuSpelling"), ("Substitutions", "MenuSubstitutions"),
            ("Speech", "MenuSpeech"), ("Select All", "MenuSelectAll"), (String(localized: "Highlight"), "MenuHighlight")]
        return icons.first { title == $0.0 || (title.hasPrefix($0.0) && ["Look Up", "Translate"].contains($0.0)) }?.1
    }

    private static func key(for title: String) -> String? {
        ["Cut": "⌘X", "Copy": "⌘C", "Paste": "⌘V", "Paste and Match Style": "⌥⇧⌘V", "Select All": "⌘A",
         String(localized: "Highlight"): "⇧⌘H"][title]
    }

    @objc func toggleManualHighlight(_ sender: Any?) {
        let text = string as NSString
        guard isEditable, text.length > 0 else { return }
        var target = selectedRange()
        guard target.location != NSNotFound, target.location <= text.length else { return }
        // The caret inside (or at the edge of) a highlight with nothing selected: Highlight takes that highlight off.
        if target.length == 0,
           let hit = manualHighlights.first(where: { $0.isValid(in: text.length) && $0.start <= target.location && target.location <= $0.end }) {
            manualHighlights.removeAll { $0 == hit }
            refreshHighlights(for: highlightedVariable)
            onHighlightsChange?(manualHighlights)
            return
        }
        if target.length == 0 {
            var start = 0
            var end = 0
            text.getLineStart(&start, end: nil, contentsEnd: &end, for: target)
            target = NSRange(location: start, length: end - start)
        }
        guard target.length > 0, NSMaxRange(target) <= text.length else { return }
        let range = target.location..<NSMaxRange(target)
        var marked = IndexSet()
        for highlight in manualHighlights where highlight.isValid(in: text.length) {
            marked.insert(integersIn: highlight.start..<highlight.end)
        }
        if marked.contains(integersIn: range) {
            marked.remove(integersIn: range)
        } else {
            marked.insert(integersIn: range)
        }
        manualHighlights = marked.rangeView.map { NoteHighlight(start: $0.lowerBound, end: $0.upperBound) }
        refreshHighlights(for: highlightedVariable)
        onHighlightsChange?(manualHighlights)
    }

    var emptyNotePrompt: String? {
        didSet {
            guard emptyNotePrompt != oldValue else { return }
            updateEmptyNoteHelp()
            needsDisplay = true
        }
    }
    var onAcceptGhost: (() -> Void)?
    var onDismissGhost: (() -> Void)?
    var onApplyPreview: (() -> Void)?
    var onDiscardPreview: (() -> Void)?
    /// While a SumTools tool works: no typing, pasting or deleting, and Esc stops the tool. Reading and selecting still work.
    var isLocked = false
    var onStopWork: (() -> Void)?
    var canFixLine: ((Int) -> Bool)?
    var onFixLine: ((Int) -> Void)?
    var onOpenSumTools: (() -> Void)?
    /// The lines a SumTools preview removes, struck through above their replacements; nil when no preview is shown
    /// (the view then shows `SumToolsReview.text` and is read-only).
    var removedPreviewRanges: [NSRange]?
    lazy var wave = TextWaveController(textView: self)
    var ghostText: String? {
        didSet {
            if ghostText != oldValue { fadeInGhost() }
            needsDisplay = true
        }
    }
    var ghostReplacesLine = false
    var animatesGhost = true
    private var ghostOpacity: CGFloat = 1
    private var ghostFade: Timer?

    /// ~150 ms fade, stepped by a timer because the ghost is drawn by hand in `draw(_:)`.
    private func fadeInGhost() {
        ghostFade?.invalidate()
        guard ghostText != nil, animatesGhost else { ghostOpacity = 1; return }
        ghostOpacity = 0
        let start = Date()
        ghostFade = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] timer in
            MainActor.assumeIsolated {
                guard let self else { return timer.invalidate() }
                self.ghostOpacity = min(1, Date().timeIntervalSince(start) / 0.15)
                self.needsDisplay = true
                if self.ghostOpacity >= 1 { timer.invalidate() }
            }
        }
    }
    var baseFontSize = NSFont.systemFontSize

    /// The caret sits at the end of a line (any line, not only the last), with nothing selected.
    var isEligibleForPrediction: Bool {
        let text = string as NSString
        let caret = selectedRange().location
        let atLineEnd = caret == text.length || CharacterSet.newlines.contains(UnicodeScalar(text.character(at: caret)) ?? " ")
        return selectedRange().length == 0 && atLineEnd &&
            hasMarkedText() == false && (undoManager?.isUndoing != true) && (undoManager?.isRedoing != true)
    }

    /// The caret's line without its line break.
    var caretLineRange: NSRange {
        let text = string as NSString
        var start = 0, contentsEnd = 0
        text.getLineStart(&start, end: nil, contentsEnd: &contentsEnd, for: NSRange(location: min(selectedRange().location, text.length), length: 0))
        return NSRange(location: start, length: contentsEnd - start)
    }

    // MARK: Completion list (AppKit's own: arrow keys, Tab/Return to accept, Esc to close, and VoiceOver come with it)

    /// The text of the caret's line up to the caret, all the lines, and the caret's line number.
    private var completionContext: (line: String, sources: [String], index: Int)? {
        let text = string as NSString
        let caret = selectedRange().location
        guard selectedRange().length == 0, caret <= text.length else { return nil }
        let before = text.substring(to: caret)
        let lineStart = (before as NSString).lineRange(for: NSRange(location: caret, length: 0)).location
        var sources = string.components(separatedBy: .newlines)
        let index = before.components(separatedBy: .newlines).count - 1
        guard sources.indices.contains(index) else { return nil }
        let line = text.substring(with: NSRange(location: lineStart, length: caret - lineStart))
        sources[index] = line
        return (line, sources, index)
    }

    private var completionCandidates: [String] {
        completionContext.map { SumlinePredictionRules.completionCandidates(for: $0.line, in: $0.sources, at: $0.index) } ?? []
    }

    var hasCompletions: Bool { rangeForUserCompletion.location != NSNotFound && completionCandidates.isEmpty == false }

    private lazy var completionPopup: CompletionPopup = {
        let popup = CompletionPopup()
        popup.onPick = { [weak self] in self?.acceptCompletion($0) }
        return popup
    }()

    var isShowingCompletions: Bool { completionPopup.isVisible }

    /// The word the caret ends; none when the caret is inside a word, so a mid-word edit never offers a replacement.
    override var rangeForUserCompletion: NSRange {
        let text = string as NSString
        let caret = selectedRange().location
        if caret < text.length, let next = Unicode.Scalar(text.character(at: caret)), next.properties.isAlphabetic || next == "_" || ("0"..."9").contains(Character(next)) {
            return NSRange(location: NSNotFound, length: 0)
        }
        guard let word = completionContext.flatMap({ SumlinePredictionRules.completionPrefix(of: $0.line) }) else {
            return NSRange(location: NSNotFound, length: 0)
        }
        let length = (word as NSString).length
        return NSRange(location: caret - length, length: length)
    }

    /// Esc and F5 reach here through `cancelOperation:`, so they still open the list on demand.
    override func complete(_ sender: Any?) { showCompletions() }

    /// Opens the list under the word before the caret, or refreshes it; the first name is preselected, so Tab takes it.
    func showCompletions() {
        guard isEditable, hasMarkedText() == false, let window, window.firstResponder === self, hasCompletions else {
            return hideCompletions()
        }
        let range = rangeForUserCompletion
        completionPopup.show(completionCandidates, typed: (string as NSString).substring(with: range),
                             anchor: firstRect(forCharacterRange: NSRange(location: range.location, length: 0), actualRange: nil),
                             in: window, font: SumlineAppearance.editorFont(size: max(baseFontSize - 1, 11)), appearance: effectiveAppearance)
    }

    func hideCompletions() { completionPopup.hide() }

    private func acceptCompletion(_ candidate: String) {
        let range = rangeForUserCompletion
        hideCompletions()
        guard range.location != NSNotFound else { return }
        insertText(candidate, replacementRange: range)
    }

    override func shouldChangeText(in affectedCharRange: NSRange, replacementString: String?) -> Bool {
        isLocked ? false : super.shouldChangeText(in: affectedCharRange, replacementString: replacementString)
    }

    override func keyDown(with event: NSEvent) {
        if isLocked, event.keyCode == 53 { // Escape
            onStopWork?()
            return
        }
        if isEditable == false, removedPreviewRanges != nil {
            switch event.keyCode {
            case 48: onApplyPreview?() // Tab
            case 53: onDiscardPreview?() // Escape
            default:
                // ⌘ shortcuts (copy, menus) still work; typing is blocked until the preview is applied or discarded.
                if event.modifierFlags.contains(.command) { super.keyDown(with: event) } else { NSSound.beep() }
            }
            return
        }
        if completionPopup.isVisible {
            switch event.keyCode {
            case 48: // Tab
                if let name = completionPopup.selection { acceptCompletion(name) }
                return
            case 125: completionPopup.move(by: 1); return // down
            case 126: completionPopup.move(by: -1); return // up
            case 36, 76: // Return: picks only a name the arrows chose, never `sin` → `sinh` behind the user's back
                let chosen = completionPopup.hasNavigated ? completionPopup.selection : nil
                if let chosen { acceptCompletion(chosen) } else { hideCompletions() } // the next Return is the line break
                return
            case 53: hideCompletions(); return // Escape
            case 123, 124, 115, 119: hideCompletions() // caret moves: left, right, home, end
            default: break
            }
        }
        if ghostText != nil, isEligibleForPrediction {
            switch event.keyCode {
            case 48, 124: // Tab, right arrow
                onAcceptGhost?()
                return
            case 53: // Escape
                ghostText = nil
                onDismissGhost?()
                return
            default:
                if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "z" {
                    ghostText = nil
                    onDismissGhost?()
                }
            }
        }
        super.keyDown(with: event)
    }

    override func setSelectedRanges(_ ranges: [NSValue], affinity: NSSelectionAffinity, stillSelecting: Bool) {
        if stillSelecting == false, ranges.count == 1, let range = ranges.first?.rangeValue,
           range.length == 0, let prefix = headingPrefix(at: range.location), range.location < NSMaxRange(prefix),
           hasMarkedText() == false {
            let start = NSValue(range: NSRange(location: NSMaxRange(prefix), length: 0))
            super.setSelectedRanges([start], affinity: affinity, stillSelecting: false)
        } else {
            super.setSelectedRanges(ranges, affinity: affinity, stillSelecting: stillSelecting)
        }
    }

    override func moveLeft(_ sender: Any?) {
        if moveBeforeHeading() == false { super.moveLeft(sender) }
    }

    override func moveBackward(_ sender: Any?) {
        if moveBeforeHeading() == false { super.moveBackward(sender) }
    }

    /// Left from the visible start of a heading skips its Markdown prefix.
    private func moveBeforeHeading() -> Bool {
        let selection = selectedRange()
        guard selection.length == 0, let prefix = headingPrefix(at: selection.location),
              hasMarkedText() == false else { return false }
        if prefix.location > 0 {
            let text = string as NSString
            var previousEnd = 0
            text.getLineStart(nil, end: nil, contentsEnd: &previousEnd,
                              for: NSRange(location: prefix.location - 1, length: 0))
            let previous = NSRange(location: previousEnd, length: 0)
            setSelectedRange(previous)
            scrollRangeToVisible(previous)
        }
        return true
    }

    override func deleteBackward(_ sender: Any?) {
        let selection = selectedRange()
        guard isEditable, hasMarkedText() == false, selection.length == 0,
              let prefix = headingPrefix(at: selection.location) else {
            super.deleteBackward(sender)
            return
        }
        breakUndoCoalescing()
        insertText("", replacementRange: prefix)
        breakUndoCoalescing()
    }

    /// Read the current text because AppKit can move the selection before the heading styles update.
    private func headingPrefix(at location: Int) -> NSRange? {
        let text = string as NSString
        guard location <= text.length else { return nil }
        var start = 0, contentsEnd = 0
        text.getLineStart(&start, end: nil, contentsEnd: &contentsEnd, for: NSRange(location: location, length: 0))
        let line = text.substring(with: NSRange(location: start, length: contentsEnd - start))
        let length = Self.headingPrefixLength(in: line)
        guard length > 0, location <= start + length else { return nil }
        return NSRange(location: start, length: length)
    }

    private static func headingPrefixLength(in line: String) -> Int {
        let prefix = line.prefix { $0 == "#" || $0 == " " || $0 == "\t" }
        return prefix.contains("#") ? prefix.utf16.count : 0
    }

    override func mouseDown(with event: NSEvent) {
        ghostText = nil
        hideCompletions()
        onDismissGhost?()
        super.mouseDown(with: event)
    }

    override func resignFirstResponder() -> Bool {
        hideCompletions()
        ghostText = nil
        onDismissGhost?()
        return super.resignFirstResponder()
    }

    override func didChangeText() {
        updateEmptyNoteHelp()
        super.didChangeText()
        wave.finish() // typing, ⌘Z or any edit ends the wave at once
        needsDisplay = true // clears the placeholder on the first keystroke
    }

    private func updateEmptyNoteHelp() {
        setAccessibilityHelp(string.isEmpty ? emptyNotePrompt : nil)
    }

    /// The caret is as tall as the text beside it, not as the line fragment: a title's fragment also holds the caption's room.
    override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn flag: Bool) {
        var rect = rect
        let location = min(selectedRange().location, max(0, (string as NSString).length - 1))
        if let textStorage, textStorage.length > 0, let font = textStorage.attribute(.font, at: location, effectiveRange: nil) as? NSFont {
            let caretFont: NSFont
            if let prefix = headingPrefix(at: selectedRange().location) {
                caretFont = prefix.location == 0 ? SumlineAppearance.titleFont(size: baseFontSize) : SumlineAppearance.sectionFont(size: baseFontSize)
            } else {
                caretFont = font
            }
            let height = SumlineAppearance.naturalLineHeight(of: caretFont)
            rect.size.height = min(rect.height, height)
        }
        super.drawInsertionPoint(in: rect, color: color, turnedOn: flag)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        drawHeadingDecorations()
        drawErrorUnderlines(in: dirtyRect)
        if string.isEmpty, let emptyNotePrompt, let textContainer {
            let padding = textContainer.lineFragmentPadding
            let origin = textContainerOrigin
            let width = max(0, textContainer.containerSize.width - 2 * padding)
            NSAttributedString(string: emptyNotePrompt, attributes: [
                .font: SumlineAppearance.editorFont(size: baseFontSize),
                .foregroundColor: SumlineAppearance.inkSecondaryColor
            ]).draw(
                with: NSRect(x: origin.x + padding, y: origin.y, width: width, height: max(0, bounds.height - origin.y)),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            )
        }
        guard let ghostText, isEligibleForPrediction, ghostText.isEmpty == false else { return }
        // Drawn right after the character before the caret, so it follows the caret's line.
        let text = string as NSString
        let caret = selectedRange().location
        guard caret > 0, CharacterSet.newlines.contains(UnicodeScalar(text.character(at: caret - 1)) ?? " ") == false,
              let layoutManager, let textContainer, let textStorage else { return }
        let glyph = layoutManager.glyphIndexForCharacter(at: caret - 1)
        let precedingRect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer)
        let origin = textContainerOrigin
        let point = NSPoint(x: origin.x + precedingRect.maxX, y: origin.y + precedingRect.minY)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: textStorage.attribute(.font, at: caret - 1, effectiveRange: nil) ?? SumlineAppearance.editorFont(size: baseFontSize),
            .foregroundColor: SumlineAppearance.ghostColor.withAlphaComponent(ghostOpacity)
        ]
        NSAttributedString(string: ghostReplacesLine ? "  → \(ghostText)" : ghostText, attributes: attributes).draw(at: point)
    }

    var errorRanges: [NSRange] = [] {
        didSet { if oldValue != errorRanges { needsDisplay = true } }
    }

    private func drawErrorUnderlines(in dirtyRect: NSRect) {
        guard !errorRanges.isEmpty, let layoutManager, let textContainer else { return }
        layoutManager.ensureLayout(for: textContainer)
        let origin = textContainerOrigin
        let length = string.utf16.count
        SumlineAppearance.errorColor.setStroke()
        for range in errorRanges where range.length > 0 && NSMaxRange(range) <= length {
            let glyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
            layoutManager.enumerateLineFragments(forGlyphRange: glyphs) { line, _, _, fragment, _ in
                let visible = NSIntersectionRange(glyphs, fragment)
                guard visible.length > 0 else { return }
                let bounds = layoutManager.boundingRect(forGlyphRange: visible, in: textContainer)
                    .offsetBy(dx: origin.x, dy: origin.y)
                guard bounds.intersects(dirtyRect) else { return }
                let baseline = origin.y + line.minY + layoutManager.location(forGlyphAt: visible.location).y
                let path = NSBezierPath()
                path.lineWidth = 1.25
                path.move(to: NSPoint(x: bounds.minX, y: baseline + 2.5))
                var x = bounds.minX
                while x < bounds.maxX {
                    let end = min(x + 4, bounds.maxX)
                    path.curve(to: NSPoint(x: end, y: baseline + 2.5),
                               controlPoint1: NSPoint(x: x + 1, y: baseline + 0.75),
                               controlPoint2: NSPoint(x: end - 1, y: baseline + 4.25))
                    x = end
                }
                path.stroke()
            }
        }
    }

    func setContent(_ value: String) {
        wave.finish()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: SumlineAppearance.editorFont(size: baseFontSize),
            .foregroundColor: SumlineAppearance.inkColor,
            .paragraphStyle: bodyParagraph
        ]
        textStorage?.setAttributedString(NSAttributedString(string: value, attributes: attributes))
        updateEmptyNoteHelp()
        typingAttributes = attributes
        styleHeadings()
    }

    /// A `#` line: the note's title (only as the first line) or a numbered section.
    struct HeadingMark: Equatable {
        let range: NSRange
        /// The `#`s and the spaces after them, hidden: the heading shows its words only.
        let prefixLength: Int
        /// `[1.0]` for sections; nil for the title.
        let number: String?
    }

    /// Every heading of the note, recounted on each restyle so section numbers follow edits anywhere.
    private(set) var headingMarks: [HeadingMark] = []
    /// `sum`/`total` lines, drawn with a rule above.
    private(set) var totalLines: [NSRange] = []
    /// Under the title, in the space its paragraph leaves: the note's summary and when it was edited.
    var titleCaption: String? { didSet { if titleCaption != oldValue { needsDisplay = true } } }
    var showsSectionNumbers = true
    private(set) var highlightedVariable: String?

    private var bodyParagraph: NSParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = SumlineAppearance.editorLineSpacing(for: baseFontSize)
        return paragraph
    }

    /// `#` lines (skipped by the engine) render as a title or numbered sections; every other line gets the editor font back
    /// and its tokens colored. With `dirty` (the range just edited) only its lines are restyled, or everything from there
    /// down when `definitionsChanged`, since a new `x = …` recolors the lines that use `x`. Without it, the whole note.
    func styleHeadings(dirty: NSRange? = nil, definitionsChanged: Bool = true) {
        guard let textStorage else { return }
        let text = string as NSString
        let body = SumlineAppearance.editorFont(size: baseFontSize)
        let title = SumlineAppearance.titleFont(size: baseFontSize)
        let section = SumlineAppearance.sectionFont(size: baseFontSize)
        let variable = SumlineAppearance.editorFont(size: baseFontSize, weight: SumlineAppearance.variableWeight)
        // The `#`s are kept in the text but drawn with no width, so a heading starts exactly where its words do.
        let hidden = SumlineAppearance.editorFont(size: 0.01)
        let base = bodyParagraph
        let titleParagraph = NSMutableParagraphStyle()
        titleParagraph.lineSpacing = (baseFontSize / 4).rounded()
        titleParagraph.paragraphSpacing = SumlineAppearance.titleSpacing(for: baseFontSize) - titleParagraph.lineSpacing

        var marks: [HeadingMark] = []
        var totals: [NSRange] = []
        var sectionCount = 0
        text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: [.byLines, .substringNotRequired]) { _, range, _, _ in
            let line = text.substring(with: range)
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("#") {
                let isTitle = range.location == 0
                if isTitle == false { sectionCount += 1 }
                marks.append(HeadingMark(range: range, prefixLength: Self.headingPrefixLength(in: line),
                                         number: isTitle ? nil : "[\(sectionCount).0]"))
            } else if NoteVariables.isAggregate(line) {
                totals.append(range)
            }
        }
        let sectionCountChanged = headingMarks.lazy.filter { $0.number != nil }.count != sectionCount
        headingMarks = marks
        totalLines = totals
        let markAt = Dictionary(marks.map { ($0.range.location, $0) }, uniquingKeysWith: { first, _ in first })

        var region = NSRange(location: 0, length: text.length)
        var scope = SyntaxScope(functionLibrary: SumlineSettings.functionLibrary)
        if let dirty, removedPreviewRanges == nil, NSMaxRange(dirty) <= text.length {
            let paragraphs = text.paragraphRange(for: dirty)
            let end = definitionsChanged || sectionCountChanged ? text.length : NSMaxRange(paragraphs)
            region = NSRange(location: paragraphs.location, length: end - paragraphs.location)
            text.enumerateSubstrings(in: NSRange(location: 0, length: paragraphs.location), options: [.byLines, .substringNotRequired]) { _, range, _, _ in
                scope.define(from: text.substring(with: range))
            }
        }
        textStorage.beginEditing()
        // Not `textColor`: it reports the colors the tokens have now, not the base ink.
        let ink = SumlineAppearance.inkColor
        text.enumerateSubstrings(in: region, options: [.byLines, .substringNotRequired]) { _, range, enclosing, _ in
            textStorage.addAttribute(.foregroundColor, value: ink, range: enclosing)
            if let mark = markAt[range.location] {
                let isTitle = mark.number == nil
                let font = isTitle ? title : section
                let paragraph = NSMutableParagraphStyle()
                paragraph.setParagraphStyle(isTitle ? titleParagraph : base)
                // Room before the words for the section number, drawn in `draw(_:)`.
                if let number = mark.number, self.showsSectionNumbers {
                    paragraph.firstLineHeadIndent = (number + "  ").size(withAttributes: [.font: section]).width
                }
                textStorage.addAttributes([.font: font, .paragraphStyle: paragraph], range: enclosing)
                textStorage.addAttributes([.font: hidden, .foregroundColor: NSColor.clear],
                                          range: NSRange(location: range.location, length: min(mark.prefixLength, range.length)))
                return
            }
            let isTotal = totals.contains { $0.location == range.location }
            textStorage.addAttributes([.font: isTotal ? section : body, .paragraphStyle: base], range: enclosing)
            for span in SyntaxHighlighter.spans(in: text.substring(with: range), scope: &scope) {
                let spanRange = NSRange(location: range.location + span.range.location, length: span.range.length)
                // A total's label reads as the line's name, in ink.
                let color = isTotal && span.role == .label ? ink : SumlineAppearance.syntaxColor(for: span.role)
                textStorage.addAttribute(.foregroundColor, value: color, range: spanRange)
                if span.role == .variable, isTotal == false { textStorage.addAttribute(.font, value: variable, range: spanRange) }
            }
        }
        for range in removedPreviewRanges ?? [] where NSMaxRange(range) <= text.length {
            textStorage.addAttributes([.foregroundColor: SumlineAppearance.inkSecondaryColor,
                                       .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                                       .strikethroughColor: SumlineAppearance.inkSecondaryColor], range: range)
        }
        textStorage.endEditing()
        let caretLine = text.lineRange(for: NSRange(location: min(selectedRange().location, text.length), length: 0))
        let caretMark = markAt[caretLine.location]
        typingAttributes[.font] = caretMark.map { $0.number == nil ? title : section } ?? body
        typingAttributes[.paragraphStyle] = base
        needsDisplay = true
    }

    /// Tints every use of `name` (the inspector's variable). Temporary attributes: the text itself is untouched.
    func refreshHighlights(for name: String?) {
        guard let layoutManager else { return }
        let text = string as NSString
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: text.length))
        highlightedVariable = name
        if let name = name?.lowercased() {
            var scope = SyntaxScope(functionLibrary: SumlineSettings.functionLibrary)
            let tint = SumlineAppearance.inspectedVariableFillColor
            text.enumerateSubstrings(in: NSRange(location: 0, length: text.length), options: [.byLines, .substringNotRequired]) { _, range, _, _ in
                let line = text.substring(with: range)
                for span in SyntaxHighlighter.spans(in: line, scope: &scope) where span.role == .variable {
                    guard (line as NSString).substring(with: span.range).lowercased() == name else { continue }
                    layoutManager.addTemporaryAttribute(.backgroundColor, value: tint,
                                                        forCharacterRange: NSRange(location: range.location + span.range.location, length: span.range.length))
                }
            }
        }
        for mark in manualHighlights where mark.isValid(in: text.length) {
            layoutManager.addTemporaryAttribute(.backgroundColor, value: SumlineAppearance.manualHighlightColor,
                forCharacterRange: NSRange(location: mark.start, length: mark.end - mark.start))
        }
    }

    /// Section numbers and their rules, the rule over each total, and the title's caption.
    private func drawHeadingDecorations() {
        guard let layoutManager, let textContainer, string.isEmpty == false else { return }
        let origin = textContainerOrigin
        let padding = textContainer.lineFragmentPadding
        let section = SumlineAppearance.sectionFont(size: baseFontSize)
        let rule = SumlineAppearance.hairlineColor
        let length = (string as NSString).length
        func fragment(at location: Int) -> (rect: CGRect, used: CGRect)? {
            guard location < length else { return nil }
            let glyph = layoutManager.glyphIndexForCharacter(at: location)
            return (layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil),
                    layoutManager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil))
        }
        for mark in headingMarks {
            guard let (rect, used) = fragment(at: mark.range.location) else { continue }
            if let number = mark.number {
                let numbered = showsSectionNumbers
                let middle = origin.y + rect.minY + SumlineAppearance.naturalLineHeight(of: section) / 2
                if numbered {
                    NSAttributedString(string: number, attributes: [.font: section, .foregroundColor: SumlineAppearance.accentColor])
                        .draw(at: NSPoint(x: origin.x + padding, y: origin.y + rect.minY))
                }
                rule.setFill()
                NSRect(x: origin.x + used.maxX + 12, y: middle.rounded(), width: max(0, bounds.maxX - (origin.x + used.maxX + 12)), height: 1).fill()
            } else if let titleCaption, let last = fragment(at: max(mark.range.location, NSMaxRange(mark.range) - 1)) {
                let title = SumlineAppearance.titleFont(size: baseFontSize)
                NSAttributedString(string: titleCaption, attributes: [
                    .font: NSFont.systemFont(ofSize: (baseFontSize * 12 / 15).rounded()),
                    .foregroundColor: SumlineAppearance.inkSecondaryColor
                ]).draw(at: NSPoint(x: origin.x + padding, y: origin.y + last.rect.minY + SumlineAppearance.naturalLineHeight(of: title) + 4))
            }
        }
        let spacing = SumlineAppearance.editorLineSpacing(for: baseFontSize)
        for total in totalLines {
            guard let (rect, _) = fragment(at: total.location) else { continue }
            rule.setFill()
            NSRect(x: origin.x + padding, y: (origin.y + rect.minY - spacing / 2).rounded(), width: bounds.maxX - origin.x - padding, height: 1).fill()
        }
    }
}

/// One caret move to the start of `line`; a new id repeats a jump to the same line.
struct EditorJump: Equatable {
    let line: Int
    let id = UUID()
}
