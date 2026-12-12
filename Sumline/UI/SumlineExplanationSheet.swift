import AppKit
import SwiftUI

/// R07 "Explaining a line": the line, the engine's numbered steps, the summary in words, Done.
struct SumlineExplanationSheet: View {
    let explanation: SumlineExplanation
    let line: CalculationLine
    /// The note title, or "Clipboard" when the line came from the clipboard.
    let context: String
    @Environment(\.dismiss) private var dismiss

    private static let resultPrefix = "Result: " // CalculatorEngine.explanationSteps ends with this step

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Line \(line.id + 1) · \(context)")
                    .font(.callout)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                Text(line.source)
                    .font(mono(16, .semibold))
                    .foregroundStyle(SumlineAppearance.ink)
                    .textSelection(.enabled)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .padding(24)
            hairline
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(explanation.steps.enumerated()), id: \.offset) { index, step in
                    stepRow(index + 1, step)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("In words:").bold().foregroundStyle(SumlineAppearance.ink)
                    Text(explanation.summary).foregroundStyle(SumlineAppearance.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
                .padding(12)
                .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
                .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).strokeBorder(SumlineAppearance.hairline))
                .padding(.top, 8)
            }
            .padding(24)
            hairline
            HStack {
                Spacer()
                Button("Copy steps", action: copySteps)
                    .buttonStyle(SumlineSecondaryButtonStyle())
                Button { dismiss() } label: { HStack(spacing: 8) { Text("Done"); KeyCap(key: "↩") } }
                    .buttonStyle(SumlinePrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .onExitCommand { dismiss() }
        .frame(width: 560)
        .background(SumlineAppearance.sidebar)
    }

    private func copySteps() {
        let steps = explanation.steps.enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        let text = [explanation.summary, steps].filter { !$0.isEmpty }.joined(separator: "\n\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    private var hairline: some View {
        Rectangle().fill(SumlineAppearance.hairline).frame(height: 1)
    }

    @ViewBuilder
    private func stepRow(_ number: Int, _ step: String) -> some View {
        let isResult = step.hasPrefix(Self.resultPrefix)
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text("\(number)")
                .foregroundStyle(SumlineAppearance.inkTertiary)
                .accessibilityHidden(true)
            if isResult {
                Text("Result").foregroundStyle(SumlineAppearance.ink)
                Spacer()
                Text(step.dropFirst(Self.resultPrefix.count))
                    .fontWeight(.semibold)
                    .foregroundStyle(SumlineAppearance.accent)
                    .textSelection(.enabled)
            } else {
                Text(step).foregroundStyle(SumlineAppearance.ink)
                Spacer()
            }
        }
        .font(mono(14))
        // One static text per step: .combine dropped the result value and gave the row an unknown role.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isResult ? Text("Result") : Text(verbatim: step))
        .accessibilityValue(isResult ? String(step.dropFirst(Self.resultPrefix.count)) : "")
        .accessibilityAddTraits(.isStaticText)
    }

    private func mono(_ size: CGFloat, _ weight: SumlineAppearance.Weight = .regular) -> Font {
        Font(SumlineAppearance.editorFont(size: size, weight: weight) as CTFont)
    }
}
