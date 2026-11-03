import SwiftUI

struct SumlineExplanationSheet: View {
    let explanation: SumlineExplanation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Explanation").font(.title2.weight(.semibold)).fontDesign(.serif)
            Text(explanation.summary)
            ForEach(Array(explanation.steps.enumerated()), id: \.offset) { _, step in
                Text(step)
            }
            Button("Close") { dismiss() }.keyboardShortcut(.defaultAction)
        }
        .padding(24).frame(minWidth: 480)
    }
}
