import Foundation

nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    struct Row: Codable, Equatable, Sendable {
        let label: String
        let result: String
    }

    static let kind = "SumlineNote"
    let noteID: UUID
    let title: String
    let total: String
    let rows: [Row]

    var noteURL: URL {
        URL(string: "sumline://note/\(noteID.uuidString)")!
    }

    static func noteID(from url: URL) -> UUID? {
        guard url.scheme == "sumline", url.host == "note", url.pathComponents.count == 2 else { return nil }
        return UUID(uuidString: url.lastPathComponent)
    }

    static var fileURL: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "SumlineWidgetAppGroup") as? String,
              !group.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("widget-note.json")
    }
}
