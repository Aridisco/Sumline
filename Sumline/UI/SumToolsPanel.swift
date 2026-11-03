import SwiftUI

/// The SumTools popover, laid out like Writing Tools: a free-text request on top, the tools below.
struct SumToolsPanel: View {
    let aiAvailable: Bool
    let running: SumTool?
    let hasPreview: Bool
    let explanation: String?
    let metadata: SumlineNoteMetadata?
    let message: String?
    @Binding var request: String
    let onRun: (SumTool) -> Void
    let onApply: () -> Void
    let onDiscard: () -> Void
    let onApplyMetadata: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("SumTools")
                    .font(.title3.weight(.semibold))
                    .fontDesign(.serif)
                Spacer()
                Button("Close", systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
            }
            if hasPreview {
                previewControls
            } else {
                tools
            }
            if let explanation {
                Text(explanation)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            if let metadata { metadataProposal(metadata) }
            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 360)
        // Same keys as in the editor, so the preview can be settled without leaving the popover.
        .onKeyPress(.tab) {
            guard hasPreview else { return .ignored }
            onApply()
            return .handled
        }
        .onKeyPress(.escape) {
            guard hasPreview else { return .ignored }
            onDiscard()
            return .handled
        }
    }

    private var tools: some View {
        VStack(alignment: .leading, spacing: 10) {
            GlassEffectContainer(spacing: 10) {
                VStack(spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: SumTool.describe.systemImage)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        TextField(SumTool.describe.title, text: $request)
                            .textFieldStyle(.plain)
                            .onSubmit { if request.isEmpty == false { onRun(.describe) } }
                        if running == .describe { ProgressView().controlSize(.small) }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .disabled(aiAvailable == false || running != nil)

                    HStack(spacing: 10) {
                        toolButton(.fixAll, large: true)
                        toolButton(.tidyUp, large: true)
                    }
                    HStack(spacing: 10) {
                        toolButton(.explain, large: false)
                        toolButton(.titleAndTags, large: false)
                    }
                }
            }
            if aiAvailable == false {
                Text("Tidy Up, Explain, Title & Tags and requests need Apple Intelligence. Fix All uses Sumline’s rules.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
        .buttonStyle(.glass)
        .buttonBorderShape(.roundedRectangle(radius: large ? 18 : 14))
        .disabled(running != nil || unavailable)
        .help(unavailable ? "Requires Apple Intelligence" : tool.title)
        .accessibilityHint(unavailable ? "Requires Apple Intelligence" : "")
    }

    private var previewControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("The changes are shown in green in the note.")
                .foregroundStyle(.secondary)
            HStack {
                Button("Discard (Esc)", action: onDiscard)
                    .buttonStyle(.glass)
                Spacer()
                Button("Apply (Tab)", action: onApply)
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func metadataProposal(_ metadata: SumlineNoteMetadata) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(metadata.title)
                .font(.headline)
                .fontDesign(.serif)
            if metadata.tags.isEmpty == false {
                Text(metadata.tags.map { "#\($0)" }.joined(separator: " "))
                    .foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Apply", action: onApplyMetadata)
                    .buttonStyle(.glassProminent)
            }
        }
    }
}
