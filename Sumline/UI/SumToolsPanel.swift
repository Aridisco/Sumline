import SwiftUI

/// The SumTools panel (sheet S2): a field to ask in words, then the tools in the order the note needs them.
/// It hangs under the toolbar button as an overlay, so it carries Sumline's own surface instead of a system popover.
/// A rewrite is reviewed in the editor; Explain answers in a card and Title & Tags at the title (sheet S4).
struct SumToolsPanel: View {
    /// What the engine found in the note, shown on the rows before anything runs.
    struct NoteState: Equatable {
        var errors = 0
        var dependents = 0
    }

    let aiAvailable: Bool
    let running: SumTool?
    /// The line Fix All is reading (from 0) and the line count.
    let progress: (line: Int, of: Int)?
    let note: NoteState
    let notice: SumToolsNotice?
    @Binding var request: String
    let onRun: (SumTool) -> Void
    let onOpenSettings: () -> Void
    let onStop: () -> Void
    let onClose: () -> Void
    /// Tidy Up stopped: mark these lines in the note.
    var onShowWhich: ([Int]) -> Void = { _ in }

    @State private var highlighted = 0
    @FocusState private var fieldFocused: Bool
    @FocusState private var panelFocused: Bool

    /// Fix All leads when there is something to fix; otherwise Tidy Up does.
    private var tools: [SumTool] {
        note.errors > 0 ? [.fixAll, .tidyUp, .explain, .titleAndTags] : [.tidyUp, .fixAll, .explain, .titleAndTags]
    }

    /// The rows in order: a typed request becomes the first one.
    private var rows: [SumTool] { request.isEmpty ? tools : [.describe] + tools.prefix(2) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            field
            Text("FOR THIS NOTE")
                .font(mono(10.5, .semibold))
                .foregroundStyle(SumlineAppearance.inkTertiary)
                .padding(EdgeInsets(top: 10, leading: 10, bottom: 4, trailing: 10))
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(rows.enumerated()), id: \.element) { index, tool in
                row(tool, number: index, highlighted: index == highlighted)
            }
            outcome
            footer
        }
        .padding(8)
        .frame(width: 340)
        .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large))
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large).strokeBorder(SumlineAppearance.hairline))
        .shadow(color: .black.opacity(0.45), radius: 22, y: 18)
        .foregroundStyle(SumlineAppearance.ink)
        // The editor holds the keyboard when the panel appears; take it once the field is on screen.
        .task {
            try? await Task.sleep(for: .milliseconds(60))
            if aiAvailable { fieldFocused = true } else { panelFocused = true }
        }
        .onChange(of: request) { highlighted = 0 }
        // The field turns off while a tool works; the panel takes the keyboard so Esc can still stop it.
        .onChange(of: running) { if running != nil { panelFocused = true } else if aiAvailable { fieldFocused = true } }
        // Keys are read here, on the panel: they reach it from the field, and from the panel itself when the field is off.
        .focusable(aiAvailable == false || running != nil)
        .focused($panelFocused)
        .focusEffectDisabled()
        .onKeyPress(.upArrow) { move(-1) }
        .onKeyPress(.downArrow) { move(1) }
        .onKeyPress(.return) { runHighlighted() }
        .onKeyPress(.escape) { running == nil ? onClose() : onStop(); return .handled }
        .onKeyPress(characters: .decimalDigits) { press in
            // With an empty field, 1–4 run a tool directly; once typing has started they are just text.
            guard request.isEmpty, let digit = Int(press.characters), (1...rows.count).contains(digit) else { return .ignored }
            highlighted = digit - 1
            return runHighlighted()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("SumTools")
        .accessibilityIdentifier("sumToolsPanel")
    }

    // MARK: Field

    private var field: some View {
        HStack(spacing: 8) {
            Image(SumTool.describe.iconName)
                .resizable()
                .frame(width: 16, height: 16)
                .foregroundStyle(SumlineAppearance.accent)
                .accessibilityHidden(true)
            TextField(aiAvailable ? "Ask SumTools to change the note…" : "Asking needs Apple Intelligence", text: $request)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($fieldFocused)
                .disabled(aiAvailable == false || running != nil)
                .accessibilityLabel(SumTool.describe.title)
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
            .strokeBorder(request.isEmpty ? SumlineAppearance.hairline : SumlineAppearance.accent))
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium + 1.5)
            .stroke(SumlineAppearance.accent.opacity(request.isEmpty ? 0 : 0.22), lineWidth: 3)
            .padding(-1.5)
            .allowsHitTesting(false))
        .animation(.easeOut(duration: 0.15), value: request.isEmpty)
    }

    // MARK: Rows

    private func row(_ tool: SumTool, number: Int, highlighted on: Bool) -> some View {
        let unavailable = tool.needsModel && aiAvailable == false
        let disabled = unavailable || (running != nil && running != tool)
        return Button { highlighted = number; onRun(tool) } label: {
            HStack(spacing: 11) {
                Image(tool.iconName)
                    .resizable()
                    .frame(width: 18, height: 18)
                    .foregroundStyle(on ? SumlineAppearance.accent : SumlineAppearance.inkSecondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title(of: tool))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(SumlineAppearance.ink)
                    Text(unavailable ? String(localized: "needs Apple Intelligence") : detail(of: tool))
                        .font(.system(size: 11.5))
                        .foregroundStyle(SumlineAppearance.inkSecondary)
                }
                .lineLimit(1)
                .truncationMode(.tail)
                Spacer(minLength: 8)
                if running == tool {
                    Text("working…")
                        .font(mono(11))
                        .foregroundStyle(SumlineAppearance.accent)
                } else {
                    SumToolsKey(tool == .describe ? "↩" : "\(request.isEmpty ? number + 1 : number)")
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 44)
            .background(on ? SumlineAppearance.selection.opacity(0.12) : .clear,
                        in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
                .strokeBorder(SumlineAppearance.selection.opacity(on ? 0.45 : 0)))
            .contentShape(.rect(cornerRadius: SumlineAppearance.Radius.medium))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
        .onHover { if $0, disabled == false { highlighted = number } }
        .accessibilityLabel(title(of: tool))
        .accessibilityValue(Text(unavailable ? String(localized: "needs Apple Intelligence") : detail(of: tool)))
        .accessibilityIdentifier(tool.title)
    }

    private func title(of tool: SumTool) -> String {
        tool == .describe ? String(localized: "Ask: “\(request)”") : tool.title
    }

    private func detail(of tool: SumTool) -> String {
        if running == tool {
            if let progress { return String(localized: "reading line \(progress.line + 1) of \(progress.of)…") }
            return String(localized: "reading the note…")
        }
        switch tool {
        case .fixAll:
            if note.errors == 0 { return String(localized: "no errors to fix") }
            let errors = note.errors == 1 ? String(localized: "1 error") : String(localized: "\(note.errors) errors")
            if aiAvailable == false { return String(localized: "Sumline’s rules: \(errors)") }
            switch note.dependents {
            case 0: return errors
            case 1: return note.errors == 1 ? String(localized: "1 error, 1 line depends on it") : String(localized: "\(errors), 1 line depends on them")
            default: return note.errors == 1 ? String(localized: "1 error, \(note.dependents) lines depend on it") : String(localized: "\(errors), \(note.dependents) lines depend on them")
            }
        case .tidyUp: return String(localized: "clearer names and units, same results")
        case .explain: return String(localized: "what this note works out, in words")
        case .titleAndTags: return String(localized: "suggest a title and tags")
        case .describe: return String(localized: "writes new lines, checked before you see them")
        }
    }

    // MARK: Outcome and footer

    @ViewBuilder
    private var outcome: some View {
        if let notice {
            SumToolsNoticeCard(notice: notice, onAction: { tool in onRun(tool) }, onShowWhich: onShowWhich)
                .padding(.top, 8)
                .transition(.opacity)
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            if running != nil {
                SumToolsKey("esc"); Text("stop · the note stays as it is")
            } else if aiAvailable {
                SumToolsKey("↑↓"); Text("choose").padding(.trailing, 6)
                SumToolsKey("↩"); Text("run").padding(.trailing, 6)
                SumToolsKey("esc"); Text("close")
            } else {
                Text("Turn on Apple Intelligence in Settings")
                Spacer(minLength: 8)
                Button("Open Settings ›", action: onOpenSettings)
                    .buttonStyle(.plain)
                    .foregroundStyle(SumlineAppearance.accent)
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(SumlineAppearance.inkTertiary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(EdgeInsets(top: 8, leading: 10, bottom: 2, trailing: 10))
        .overlay(alignment: .top) { Rectangle().fill(SumlineAppearance.hairline).frame(height: 1) }
        .padding(.top, 6)
    }

    // MARK: Keys

    private func move(_ step: Int) -> KeyPress.Result {
        highlighted = min(max(highlighted + step, 0), rows.count - 1)
        return .handled
    }

    private func runHighlighted() -> KeyPress.Result {
        guard rows.indices.contains(highlighted), running == nil else { return .ignored }
        let tool = rows[highlighted]
        guard tool.needsModel == false || aiAvailable else { return .handled }
        onRun(tool)
        return .handled
    }

    private func mono(_ size: CGFloat, _ weight: SumlineAppearance.Weight = .regular) -> Font {
        Font(SumlineAppearance.editorFont(size: size, weight: weight) as CTFont)
    }
}

/// A key on a row or in the footer: mono, a hairline cap.
struct SumToolsKey: View {
    let key: String
    init(_ key: String) { self.key = key }

    var body: some View {
        Text(key)
            .font(Font(SumlineAppearance.editorFont(size: 10.5) as CTFont))
            .foregroundStyle(SumlineAppearance.inkSecondary)
            .padding(.horizontal, 5)
            .frame(height: 18)
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small).strokeBorder(SumlineAppearance.hairline))
            .accessibilityHidden(true)
    }
}


/// Explain's answer, under the SumTools button (sheet S4 · J). Written from the engine's results only.
struct SumToolsExplanationCard: View {
    let text: String
    let onCopy: () -> Void
    let onAddAsComment: () -> Void
    let onClose: () -> Void
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image("IconExplain").resizable().frame(width: 16, height: 16).foregroundStyle(SumlineAppearance.accent)
                    .accessibilityHidden(true)
                Text("What this note works out").font(.system(size: 13, weight: .semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            Text(text)
                .font(.system(size: 12.5))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .padding(.top, 10)
            Text("Written from Sumline’s results only.")
                .font(.system(size: 11))
                .foregroundStyle(SumlineAppearance.inkTertiary)
                .padding(.top, 10)
            HStack(spacing: 6) {
                Button(copied ? "Copied" : "Copy") { onCopy(); copied = true }
                    .buttonStyle(SumToolsChipStyle(filled: false, large: true))
                Button("Add as comment", action: onAddAsComment)
                    .buttonStyle(SumToolsChipStyle(filled: false, large: true))
            }
            .padding(.top, 12)
        }
        .foregroundStyle(SumlineAppearance.ink)
        .padding(16)
        .frame(width: 300, alignment: .leading)
        .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large))
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large).strokeBorder(SumlineAppearance.hairline))
        .shadow(color: .black.opacity(0.45), radius: 22, y: 18)
        .onExitCommand(perform: onClose)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Explanation")
        .accessibilityIdentifier("sumToolsExplanation")
    }
}


/// Why SumTools left the note as it was (sheet S4 · M): short, specific, and never a change to the note.
enum SumToolsNotice: Equatable {
    case nothingToFix, alreadyTidy, stopped, nothingToAdd
    /// Tidy Up stopped because it would have changed the results on these lines of the note.
    case resultsWouldChange(lines: [Int])
    case failed(SumTool)
    case noteChanged(SumTool)
}

struct SumToolsNoticeCard: View {
    let notice: SumToolsNotice
    let onAction: (SumTool) -> Void
    var onShowWhich: ([Int]) -> Void = { _ in }

    /// "It would have changed 2 results…", with the count the engine found.
    static func resultsText(count: Int) -> String {
        switch count {
        case ..<1: String(localized: "It would have changed some results, so the note was left as it is.")
        case 1: String(localized: "It would have changed 1 result, so the note was left as it is.")
        default: String(localized: "It would have changed \(count) results, so the note was left as it is.")
        }
    }

    private var content: (icon: String, tone: Color, title: LocalizedStringKey, text: LocalizedStringKey, action: (LocalizedStringKey, () -> Void)?) {
        switch notice {
        case .nothingToFix:
            ("IconFix", SumlineAppearance.accent, "Nothing to fix", "No errors or odd units in this note.", nil)
        case .alreadyTidy:
            ("IconTidy", SumlineAppearance.accent, "Already tidy", "Tidy Up found nothing clearer to write.", nil)
        case .resultsWouldChange(let lines):
            ("IconTidy", SumlineAppearance.error, "Tidy Up stopped", LocalizedStringKey(Self.resultsText(count: lines.count)),
             lines.isEmpty ? nil : ("Show which", { onShowWhich(lines) }))
        case .failed(let tool):
            ("SumTools", SumlineAppearance.error, "SumTools couldn’t finish", "The model didn’t answer. Nothing in the note changed.", ("Try Again", { onAction(tool) }))
        case .stopped:
            ("IconUndo", SumlineAppearance.inkSecondary, "Stopped", "You pressed Esc. The note is as it was.", nil)
        case .noteChanged(let tool):
            ("IconExplain", SumlineAppearance.inkSecondary, "The note changed", "You edited the note while SumTools worked, so nothing was changed. Run it again on the new text.", ("Run Again", { onAction(tool) }))
        case .nothingToAdd:
            ("IconSuggest", SumlineAppearance.inkSecondary, "Nothing to add", "The request didn’t give lines the engine could check. Try saying it another way.", nil)
        }
    }

    var body: some View {
        let item = content
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(item.icon).resizable().frame(width: 18, height: 18).foregroundStyle(item.tone)
                    .accessibilityHidden(true)
                Text(item.title).font(.system(size: 13, weight: .semibold))
            }
            Text(item.text)
                .font(.system(size: 12))
                .lineSpacing(2)
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
            if let action = item.action {
                Button(action.0, action: action.1)
                    .buttonStyle(SumToolsChipStyle(filled: false, large: true))
                    .padding(.top, 12)
            }
        }
        .foregroundStyle(SumlineAppearance.ink)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large))
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large).strokeBorder(SumlineAppearance.hairline))
        // A card with a button keeps it as its own element, so VoiceOver and keyboard users can press it.
        .accessibilityElement(children: item.action == nil ? .combine : .contain)
        .accessibilityIdentifier("sumToolsNotice")
    }
}
