import SwiftUI

struct NoteCardView: View {
    let note: Note
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var preview: String {
        var lines = note.text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.isEmpty == false }
        if let first = lines.first, first.trimmingCharacters(in: CharacterSet(charactersIn: "# ")) == note.title {
            lines.removeFirst()
        }
        return lines.isEmpty ? String(localized: "No calculations yet") : lines.joined(separator: "  ")
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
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
                    .foregroundStyle(isSelected ? Color.primary.opacity(0.66) : Color.secondary.opacity(0.56))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? SumlineAppearance.canvas : .clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? SumlineAppearance.hairline : .clear)
            }
        }
        .buttonStyle(NoteCardButtonStyle())
        .accessibilityLabel("\(note.title), modified \(note.modifiedAt.formatted(date: .abbreviated, time: .shortened))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(reduceMotion ? .easeOut(duration: 0.14) : .smooth(duration: 0.22), value: isSelected)
    }
}
