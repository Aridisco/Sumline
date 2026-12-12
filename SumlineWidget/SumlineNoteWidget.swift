import Foundation
import SwiftUI
import WidgetKit

@main
struct SumlineNoteWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: NoteTimeline()) { entry in
            NoteWidgetView(note: entry.note)
                .containerBackground(SumlineAppearance.sidebar, for: .widget)
        }
        .configurationDisplayName("Sumline Note")
        .description("See the total of a pinned note or your latest calculations.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct NoteEntry: TimelineEntry {
    let date = Date()
    let note: WidgetSnapshot?
}

private struct NoteTimeline: TimelineProvider {
    func placeholder(in context: Context) -> NoteEntry { sample }

    func getSnapshot(in context: Context, completion: @escaping (NoteEntry) -> Void) {
        completion(context.isPreview ? sample : current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NoteEntry>) -> Void) {
        completion(Timeline(entries: [current()], policy: .after(.now.addingTimeInterval(3600))))
    }

    private func current() -> NoteEntry {
        guard let url = WidgetSnapshot.fileURL, let data = try? Data(contentsOf: url) else { return NoteEntry(note: nil) }
        return NoteEntry(note: try? JSONDecoder().decode(WidgetSnapshot.self, from: data))
    }

    private var sample: NoteEntry {
        NoteEntry(note: WidgetSnapshot(noteID: UUID(), title: String(localized: "Lisbon trip"), total: "998.4 EUR", rows: [
            .init(label: String(localized: "Flights"), result: "378 EUR"),
            .init(label: String(localized: "Hotel"), result: "360 EUR")
        ]))
    }
}

private struct NoteWidgetView: View {
    let note: WidgetSnapshot?
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let note {
                Text(note.title)
                    .font(Font(SumlineAppearance.editorFont(size: 12)))
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 2)
                if family == .systemMedium {
                    ForEach(Array(note.rows.enumerated()), id: \.offset) { _, row in
                        HStack {
                            Text(row.label).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(row.result).lineLimit(1).minimumScaleFactor(0.65)
                        }
                        .font(Font(SumlineAppearance.editorFont(size: 12)))
                        .foregroundStyle(SumlineAppearance.ink)
                        .accessibilityElement(children: .combine)
                    }
                    Divider().overlay(SumlineAppearance.hairline)
                }
                Text(note.total)
                    .font(Font(SumlineAppearance.editorFont(size: family == .systemSmall ? 22 : 17, weight: .semibold)))
                    .foregroundStyle(SumlineAppearance.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .accessibilityLabel("Total: \(note.total)")
            } else {
                Text("No calculations yet")
                    .font(Font(SumlineAppearance.editorFont(size: 13)))
                    .foregroundStyle(SumlineAppearance.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .privacySensitive()
        .widgetURL(note?.noteURL)
    }
}
