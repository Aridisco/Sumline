import AppKit

/// The suggestion list under the word being typed: a flat panel that never takes focus, so the editor keeps
/// the caret and `PredictiveTextView` forwards the keys (Tab picks, ↑↓ move, Esc closes).
@MainActor
final class CompletionPopup {
    /// shortcut: names past the eighth are not reachable; typing another letter narrows the list.
    static let maxRows = 8
    var onPick: (String) -> Void = { _ in }
    private(set) var selected = 0
    /// The arrows moved the selection, so Return may pick it; otherwise Return stays a line break.
    private(set) var hasNavigated = false
    private let panel = CompletionPanel()
    private var rows: [CompletionRow] = []

    var isVisible: Bool { panel.isVisible }
    var selection: String? { rows.indices.contains(selected) ? rows[selected].candidate : nil }

    /// `anchor` is the screen rect of the first typed letter; the panel opens below it, or above when the screen ends.
    func show(_ candidates: [String], typed: String, anchor: NSRect, in window: NSWindow, font: NSFont, appearance: NSAppearance) {
        let names = Array(candidates.prefix(Self.maxRows))
        guard names.isEmpty == false else { return hide() }
        let wasVisible = isVisible
        let previousTop = wasVisible ? rows.first?.candidate : nil
        // Rows sit 4 pt in, so their medium corners stay concentric with the panel's large ones.
        let inset = SumlineAppearance.Radius.large - SumlineAppearance.Radius.medium, textInset: CGFloat = 10, hint: CGFloat = 22
        let rowHeight = ceil(font.ascender - font.descender) + 10
        let textWidth = names.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
        let size = NSSize(width: ceil(textWidth) + 2 * (inset + textInset) + hint, height: rowHeight * CGFloat(names.count) + 2 * inset)

        let content = NSView(frame: NSRect(origin: .zero, size: size))
        rows = names.enumerated().map { index, name in
            let row = CompletionRow(candidate: name, typed: typed, font: font,
                                    frame: NSRect(x: inset, y: size.height - inset - rowHeight * CGFloat(index + 1), width: size.width - 2 * inset, height: rowHeight))
            row.onClick = { [weak self] in self?.onPick(name) }
            content.addSubview(row)
            return row
        }
        selected = 0
        hasNavigated = false
        rows[0].isSelected = true

        // Flat, like the rest of Colonna: the sidebar surface with a hairline, no glass.
        content.wantsLayer = true
        content.layer?.cornerRadius = SumlineAppearance.Radius.large
        content.layer?.cornerCurve = .continuous
        content.layer?.borderWidth = 1
        content.layer?.masksToBounds = true
        content.appearance = appearance
        appearance.performAsCurrentDrawingAppearance {
            content.layer?.backgroundColor = SumlineAppearance.sidebarColor.cgColor
            content.layer?.borderColor = SumlineAppearance.hairlineColor.cgColor
        }
        panel.contentView = content
        panel.appearance = appearance

        var origin = NSPoint(x: anchor.minX - inset - textInset, y: anchor.minY - size.height - 4)
        if let screen = (window.screen ?? NSScreen.main)?.visibleFrame {
            if origin.y < screen.minY { origin.y = anchor.maxY + 4 }
            origin.x = min(max(origin.x, screen.minX + 4), screen.maxX - size.width - 4)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)

        guard wasVisible == false else {
            if previousTop != names[0] { announce(names[0]) } // the list narrowed to a new first name
            return
        }
        window.addChildWindow(panel, ordered: .above)
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            panel.alphaValue = 1
        } else {
            panel.alphaValue = 0
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                panel.animator().alphaValue = 1
            }
        }
        panel.orderFront(nil)
        announce(names[0])
    }

    /// Focus stays in the editor, so VoiceOver hears the selected name only through an announcement.
    private func announce(_ name: String) {
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested,
                             userInfo: [.announcement: String(localized: "\(name), suggestion. Press Tab to accept.")])
    }

    func move(by step: Int) {
        guard rows.isEmpty == false else { return }
        rows[selected].isSelected = false
        selected = (selected + step + rows.count) % rows.count
        rows[selected].isSelected = true
        hasNavigated = true
        announce(rows[selected].candidate)
    }

    func hide() {
        guard panel.isVisible else { return }
        panel.parent?.removeChildWindow(panel)
        panel.orderOut(nil)
        rows = []
    }
}

private final class CompletionPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        setAccessibilityLabel(String(localized: "Suggestions"))
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// One name: the typed part dimmed, the rest in full ink; the selected row is a lime band with a ⇥ hint.
private final class CompletionRow: NSView, NSAccessibilityButton {
    let candidate: String
    private let typed: String
    private let font: NSFont
    var onClick: () -> Void = {}
    var isSelected = false {
        didSet {
            needsDisplay = true
            setAccessibilitySelected(isSelected)
        }
    }

    init(candidate: String, typed: String, font: NSFont, frame: NSRect) {
        self.candidate = candidate
        self.typed = typed
        self.font = font
        super.init(frame: frame)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(candidate)
        setAccessibilityEnabled(true)
    }

    override func accessibilityPerformPress() -> Bool {
        onClick()
        return true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onClick() }

    override func draw(_ dirtyRect: NSRect) {
        if isSelected {
            SumlineAppearance.editorSelectionFillColor.setFill() // the 16% lime left the dimmed prefix at 4.45:1 in dark mode
            NSBezierPath(roundedRect: bounds, xRadius: SumlineAppearance.Radius.medium, yRadius: SumlineAppearance.Radius.medium).fill()
        }
        let primary = SumlineAppearance.inkColor
        let dimmed = SumlineAppearance.inkSecondaryColor
        let text = NSMutableAttributedString(string: candidate, attributes: [.font: font, .foregroundColor: primary])
        if candidate.lowercased().hasPrefix(typed.lowercased()) {
            text.addAttribute(.foregroundColor, value: dimmed, range: NSRange(location: 0, length: (typed as NSString).length))
        }
        text.draw(at: NSPoint(x: 10, y: (bounds.height - text.size().height) / 2))
        if isSelected {
            let tab = NSAttributedString(string: "⇥", attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium),
                                                                 .foregroundColor: SumlineAppearance.inkSecondaryColor])
            tab.draw(at: NSPoint(x: bounds.width - 10 - tab.size().width, y: (bounds.height - tab.size().height) / 2))
        }
    }
}
