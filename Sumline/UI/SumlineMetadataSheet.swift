import SwiftUI

struct SumlineMetadataSheet: View {
    let metadata: SumlineNoteMetadata
    let apply: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Note Metadata").font(.title2.weight(.semibold)).fontDesign(.serif)
            LabeledContent("Title", value: metadata.title)
            Text(metadata.summary)
            Text(metadata.tags.map { "#\($0)" }.joined(separator: " ")).foregroundStyle(.secondary)
            Text("Review the metadata before applying it to the note.").font(.footnote).foregroundStyle(.secondary)
            HStack {
                Button("Cancel", role: .cancel) { dismiss() }
                Spacer()
                Button("Apply") { apply(); dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(24).frame(minWidth: 440)
    }
}
