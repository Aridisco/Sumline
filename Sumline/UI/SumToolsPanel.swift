import SwiftUI

/// The SumTools popover, laid out like Writing Tools: a free-text request on top, the tools below.
/// A rewrite it makes is reviewed in the editor and in the inspector's column (`SumToolsProposalView`).
struct SumToolsPanel: View {
    let aiAvailable: Bool
    let running: SumTool?
    let explanation: String?
    let metadata: SumlineNoteMetadata?
    let message: String?
    @Binding var request: String
    let onRun: (SumTool) -> Void
    let onApplyMetadata: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("SumTools")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Close", systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            tools
            if let explanation {
                Text(explanation)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            if let metadata { metadataProposal(metadata) }
            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 360)
        .foregroundStyle(SumlineAppearance.ink)
        .background(SumlineAppearance.sidebar)
        .background(PopoverAccessibilityLabel(label: "SumTools"))
    }

    private var tools: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: SumTool.describe.systemImage)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .accessibilityHidden(true)
                TextField(SumTool.describe.title, text: $request)
                    .textFieldStyle(.plain)
                    .accessibilityLabel(SumTool.describe.title)
                    .onSubmit { if request.isEmpty == false { onRun(.describe) } }
                if running == .describe { ProgressView().controlSize(.small) }
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).strokeBorder(SumlineAppearance.hairline))
            .disabled(aiAvailable == false || running != nil)

            HStack(spacing: 10) {
                toolButton(.fixAll, large: true)
                toolButton(.tidyUp, large: true)
            }
            HStack(spacing: 10) {
                toolButton(.explain, large: false)
                toolButton(.titleAndTags, large: false)
            }
            if aiAvailable == false {
                Text("Tidy Up, Explain, Title & Tags and requests need Apple Intelligence. Fix All uses Sumline’s rules.")
                    .font(.caption)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func toolButton(_ tool: SumTool, large: Bool) -> some View {
        let unavailable = tool.needsModel && aiAvailable == false
        return Button { onRun(tool) } label: {
            VStack(spacing: large ? 8 : 5) {
                if running == tool {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: tool.systemImage)
                        .font(large ? .title3 : .body)
                }
                Text(tool.title)
                    .font(large ? .body : .caption)
            }
            .frame(maxWidth: .infinity, minHeight: large ? 64 : 44)
        }
        .buttonStyle(SumToolTileStyle())
        .disabled(running != nil || unavailable)
        .help(unavailable ? "Requires Apple Intelligence" : tool.title)
        .accessibilityHint(unavailable ? "Requires Apple Intelligence" : "")
    }

    private func metadataProposal(_ metadata: SumlineNoteMetadata) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(metadata.title)
                .font(.headline)
            if metadata.tags.isEmpty == false {
                Text(metadata.tags.map { "#\($0)" }.joined(separator: " "))
                    .foregroundStyle(SumlineAppearance.inkSecondary)
            }
            HStack {
                Spacer()
                Button("Apply", action: onApplyMetadata)
                    .buttonStyle(SumlinePrimaryButtonStyle())
            }
        }
    }
}

/// A tool in the popover: a hairline tile on the editor's ground, the accent ring under the pointer's press (lime mark is ~2:1 on white).
private struct SumToolTileStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(SumlineAppearance.ink)
            .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).strokeBorder(configuration.isPressed ? SumlineAppearance.accent : SumlineAppearance.hairline))
            .contentShape(.rect(cornerRadius: SumlineAppearance.Radius.medium))
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// Names the AppKit popover window, which SwiftUI's `.popover` leaves without a description for VoiceOver.
private struct PopoverAccessibilityLabel: NSViewRepresentable {
    let label: String

    func makeNSView(context: Context) -> NSView { Probe(label: label) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    private final class Probe: NSView {
        let label: String
        init(label: String) { self.label = label; super.init(frame: .zero) }
        required init?(coder: NSCoder) { nil }
        override func viewDidMoveToWindow() { window?.setAccessibilityLabel(label) }
    }
}
