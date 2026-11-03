import SwiftUI

/// Results positioned at the editor's real line frames, so they stay aligned through scrolling and wrapping.
struct ResultsColumnView: View {
    let lines: [CalculationLine]
    let lineFrames: [CGRect]
    let onExplain: (CalculationLine) -> Void
    let onCorrect: (CalculationLine) -> Void
    let copiedLine: Int?
    let onCopy: (CalculationLine) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(lines) { line in
                if line.id < lineFrames.count {
                    let frame = lineFrames[line.id]
                    ResultLineView(line: line, onExplain: onExplain, onCorrect: onCorrect,
                                   isShowingCopied: copiedLine == line.id, onCopy: onCopy)
                        .frame(height: frame.height, alignment: .top)
                        .offset(y: frame.minY)
                }
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Calculation results")
    }
}
