import SwiftUI

/// One row of the notes sidebar; selection and its highlight come from the system list.
struct NoteCardView: View {
    let note: Note

    private var preview: String {
        var lines = note.text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.isEmpty == false }
        // The first line usually is the title, or a `#` heading that repeats it.
        if let first = lines.first, first.hasPrefix("#") || first.trimmingCharacters(in: CharacterSet(charactersIn: "# ")) == note.title {
            lines.removeFirst()
        }
        return lines.isEmpty ? String(localized: "No calculations yet") : lines.joined(separator: "  ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(note.title)
                .font(.body.weight(.medium))
                .fontDesign(.serif)
                .lineLimit(1)
            Text(preview)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(note.modifiedAt, format: .relative(presentation: .named))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(note.title), modified \(note.modifiedAt.formatted(date: .abbreviated, time: .shortened))")
    }
}
