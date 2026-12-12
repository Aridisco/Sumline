import AppKit
import SwiftUI

@MainActor
final class QuickCalculationPanel {
    static let shared = QuickCalculationPanel()
    private var panel: NSPanel?
    private let session = QuickCalculationSession()

    func show(store: NoteStore, rates: CurrencyRateStore, openMain: @escaping () -> Void) {
        NSApp.activate()
        if let panel, panel.isVisible {
            panel.makeKeyAndOrderFront(nil)
            panel.makeFirstResponder(panel.initialFirstResponder)
            return
        }
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 480, height: 190),
                            styleMask: [.titled, .fullSizeContentView, .utilityWindow],
                            backing: .buffered, defer: false)
        panel.title = String(localized: "Mini Window")
        panel.identifier = NSUserInterfaceItemIdentifier("quickCalculation")
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        panel.isMovableByWindowBackground = true
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.contentViewController = NSHostingController(rootView: QuickCalculationView(
            session: session, rates: rates, close: { [weak panel] in panel?.close() },
            openAsNote: { [weak panel] expression in
                store.importText(expression, named: "")
                panel?.close()
                openMain()
            }
        ))
        panel.center()
        self.panel = panel
        panel.makeKeyAndOrderFront(nil)
        if let field = panel.initialFirstResponder {
            panel.makeFirstResponder(field)
        }
    }
}

@Observable
private final class QuickCalculationSession {
    struct Entry: Identifiable {
        let id = UUID()
        let expression: String
        let result: String?
    }

    var expression = ""
    var recent: [Entry] = []

    func remember(_ entry: Entry) {
        guard entry.result != nil else { return }
        recent.removeAll { $0.expression == entry.expression }
        recent.insert(entry, at: 0)
        if recent.count > 2 { recent.removeLast() }
    }
}

private struct QuickCalculationView: View {
    @Bindable var session: QuickCalculationSession
    let rates: CurrencyRateStore
    let close: () -> Void
    let openAsNote: (String) -> Void
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue

    var body: some View {
        let expression = session.expression.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = CalculatorEngine(rates: rates.current).evaluate(document: expression).first
        let formatted = line?.formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard)
        let result = formatted.map { line?.result?.usedRates == true && rates.current.isStale ? "≈ \($0)" : $0 }
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Capsule().fill(SumlineAppearance.mark).frame(width: 14, height: 4).accessibilityHidden(true)
                QuickExpressionField(
                    text: $session.expression, font: SumlineAppearance.editorFont(size: fontSize),
                    submit: { copy(expression, result: result) },
                    open: { openNote(expression, result: result) }, close: close
                )
                if let result {
                    Text(result)
                        .font(Font(SumlineAppearance.editorFont(size: fontSize, weight: .semibold)))
                        .foregroundStyle(SumlineAppearance.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("quickResult")
                }
            }
            .padding(16)
            if let message = line?.message, !expression.isEmpty {
                Text(message)
                    .font(Font(SumlineAppearance.editorFont(size: 12)))
                    .foregroundStyle(SumlineAppearance.error)
                    .padding([.horizontal, .bottom], 16)
            }
            if !session.recent.isEmpty {
                Divider().overlay(SumlineAppearance.hairline)
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(session.recent) { entry in
                        HStack(alignment: .firstTextBaseline) {
                            Text(entry.expression).lineLimit(1)
                            Spacer()
                            Text(entry.result ?? "")
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .font(Font(SumlineAppearance.editorFont(size: max(12, fontSize - 3))))
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .padding(12)
            }
            Divider().overlay(SumlineAppearance.hairline)
            HStack {
                Button(action: { copy(expression, result: result) }) {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .disabled(result == nil)
                Button {
                    openNote(expression, result: result)
                } label: {
                    HStack { KeyCap(key: "⌘↩"); Text("Open as Note") }
                }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(expression.isEmpty)
                Spacer()
                Button(action: close) {
                    HStack { Text("Close"); KeyCap(key: "esc") }
                }
                .keyboardShortcut(.cancelAction)
            }
            .font(Font(SumlineAppearance.editorFont(size: 12)))
            .foregroundStyle(SumlineAppearance.inkSecondary)
            .buttonStyle(.borderless)
            .padding(12)
        }
        .background(SumlineAppearance.sidebar)
        .foregroundStyle(SumlineAppearance.ink)
        .frame(width: 480)
        .onExitCommand(perform: close)
    }

    private func openNote(_ expression: String, result: String?) {
        guard !expression.isEmpty else { return }
        session.remember(.init(expression: expression, result: result))
        openAsNote(expression)
    }

    private func copy(_ expression: String, result: String?) {
        guard let result else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(result, forType: .string)
        session.remember(.init(expression: expression, result: result))
    }
}

private struct QuickExpressionField: NSViewRepresentable {
    @Binding var text: String
    let font: NSFont
    let submit: () -> Void
    let open: () -> Void
    let close: () -> Void

    func makeNSView(context: Context) -> NSTextField {
        let field = ExpressionTextField()
        field.placeholderString = String(localized: "Calculation")
        field.setAccessibilityLabel(String(localized: "Calculation"))
        field.setAccessibilityIdentifier("quickExpression")
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.cell?.lineBreakMode = .byClipping
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.field = self
        field.font = font
        if field.stringValue != text { field.stringValue = text }
    }

    func makeCoordinator() -> Coordinator { Coordinator(field: self) }

    private final class ExpressionTextField: NSTextField {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let panel = window as? NSPanel else { return }
            panel.initialFirstResponder = self
            if panel.isKeyWindow { panel.makeFirstResponder(self) }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var field: QuickExpressionField

        init(field: QuickExpressionField) {
            self.field = field
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let input = notification.object as? NSTextField else { return }
            field.text = input.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            switch command {
            case #selector(NSResponder.insertNewline(_:)):
                if NSApp.currentEvent?.modifierFlags.contains(.command) == true {
                    field.open()
                } else {
                    field.submit()
                }
            case #selector(NSResponder.cancelOperation(_:)):
                field.close()
            default:
                return false
            }
            return true
        }
    }
}
