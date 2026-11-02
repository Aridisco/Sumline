import SwiftUI

struct NoteCardView: View {
    let note: Note
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(note.title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text(note.text.replacingOccurrences(of: "\n", with: " "))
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
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Color.primary.opacity(0.1) : .clear)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? Color.primary.opacity(0.1) : .clear)
            }
        }
        .buttonStyle(NoteCardButtonStyle())
        .accessibilityLabel("\(note.title), modified \(note.modifiedAt.formatted(date: .abbreviated, time: .shortened))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(reduceMotion ? .easeOut(duration: 0.14) : .smooth(duration: 0.22), value: isSelected)
    }
}
