import SwiftUI

struct SumlineWindowChromeView: View {
    let showingSidebar: Bool
    let isAIWorking: Bool
    @Binding var workflow: SumlineWorkflow
    let onToggleSidebar: () -> Void
    let onNewCalculation: () -> Void
    let onImport: () -> Void
    let onImportReceipt: () -> Void
    let onAnalyzeNote: () -> Void
    let onExport: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            if showingSidebar == false {
                Color.clear
                    .frame(width: 66, height: 1)

                ChromeButton(
                    title: "Show notes",
                    systemImage: "sidebar.left",
                    action: onToggleSidebar
                )
            }

            Spacer(minLength: 0)

            if isAIWorking {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Assistant is working")
            }

            Menu("File actions", systemImage: "ellipsis") {
                Button("Generate Note Metadata", systemImage: "tag", action: onAnalyzeNote)
                Picker("Workflow", selection: $workflow) {
                    ForEach(SumlineWorkflow.allCases) { workflow in
                        Text(workflow.rawValue).tag(workflow)
                    }
                }
                Divider()
                Button("Import Note", systemImage: "square.and.arrow.down", action: onImport)
                Button("Import Receipt or Document", systemImage: "doc.viewfinder", action: onImportReceipt)
                Button("Export Note", systemImage: "square.and.arrow.up", action: onExport)
            }
            .labelStyle(.iconOnly)
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .frame(width: 30, height: 30)
            .accessibilityIdentifier("File actions")

            ChromeButton(
                title: "New calculation",
                systemImage: "plus",
                identifier: "newCalculation",
                inputLabels: ["New note", "Add calculation"],
                action: onNewCalculation
            )
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }
}

private struct ChromeButton: View {
    let title: String
    let systemImage: String
    var identifier: String?
    var inputLabels: [String] = []
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 30, height: 30)
        }
        .buttonStyle(ChromeButtonStyle())
        .foregroundStyle(.secondary)
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier ?? title)
        .accessibilityInputLabels(inputLabels.isEmpty ? [title] : [title] + inputLabels)
        .help(title)
    }
}

private struct ChromeButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary.opacity(configuration.isPressed ? 0.72 : 0.9))
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
            .animation(.easeOut(duration: reduceMotion ? 0.08 : 0.13), value: configuration.isPressed)
    }
}
