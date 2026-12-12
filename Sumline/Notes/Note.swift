import Foundation

nonisolated struct Note: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var text: String
    var createdAt: Date
    var modifiedAt: Date
    var summary: String
    var tags: [String]
    var folderID: UUID?
    var pinned: Bool
    var appearance: SidebarItemAppearance?
    var highlights: [NoteHighlight]?
    /// Set by rename or applied metadata; otherwise the title follows the first line of the text.
    var hasCustomTitle: Bool

    init(id: UUID, title: String, text: String, createdAt: Date, modifiedAt: Date, summary: String = "", tags: [String] = [], hasCustomTitle: Bool = false, folderID: UUID? = nil, pinned: Bool = false) {
        self.id = id
        self.title = title
        self.text = text
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.summary = summary
        self.tags = tags
        self.hasCustomTitle = hasCustomTitle
        self.folderID = folderID
        self.pinned = pinned
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, text, createdAt, modifiedAt, summary, tags, hasCustomTitle, folderID, pinned, appearance, highlights
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        text = try container.decode(String.self, forKey: .text)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        modifiedAt = try container.decode(Date.self, forKey: .modifiedAt)
        summary = try container.decodeIfPresent(String.self, forKey: .summary) ?? ""
        tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        hasCustomTitle = try container.decodeIfPresent(Bool.self, forKey: .hasCustomTitle) ?? false
        folderID = try container.decodeIfPresent(UUID.self, forKey: .folderID)
        pinned = try container.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        appearance = try container.decodeIfPresent(SidebarItemAppearance.self, forKey: .appearance)
        highlights = try container.decodeIfPresent([NoteHighlight].self, forKey: .highlights)
    }

    static let starter = Note(
        id: UUID(),
        title: "My Calculations",
        text: "# My Calculations\n\nPrice: $10\nFee: 4 GBP in EUR\nsum in USD - 4%\n\ntoday + 2 weeks\n20 ml in tea spoons\n20% of 30 cm",
        createdAt: .now,
        modifiedAt: .now,
        summary: "",
        tags: []
    )
}

nonisolated struct NoteFolder: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var name: String
    var appearance: SidebarItemAppearance?
}

nonisolated struct SidebarItemAppearance: Codable, Equatable, Sendable {
    var symbol: String?
    /// A single emoji used instead of the symbol. Optional, so files written before it existed still load.
    var emoji: String?
    var color: String?
}

/// Offsets in UTF-16, matching the editor's NSTextView selection.
nonisolated struct NoteHighlight: Codable, Equatable, Sendable {
    let start: Int
    let end: Int

    func isValid(in length: Int) -> Bool { start >= 0 && start < end && end <= length }

    static func remap(_ marks: [Self], from oldText: String, to newText: String) -> [Self] {
        let old = oldText as NSString
        let new = newText as NSString
        var start = 0
        while start < min(old.length, new.length), old.character(at: start) == new.character(at: start) {
            start += 1
        }
        var oldEnd = old.length
        var newEnd = new.length
        while oldEnd > start, newEnd > start, old.character(at: oldEnd - 1) == new.character(at: newEnd - 1) {
            oldEnd -= 1
            newEnd -= 1
        }
        var adjusted = IndexSet()
        for mark in marks where mark.isValid(in: old.length) {
            if mark.start < start { adjusted.insert(integersIn: mark.start..<min(mark.end, start)) }
            if mark.end > oldEnd {
                let delta = newEnd - oldEnd
                adjusted.insert(integersIn: (max(mark.start, oldEnd) + delta)..<(mark.end + delta))
            }
            if mark.start < start, mark.end > oldEnd {
                adjusted.insert(integersIn: start..<newEnd)
            }
        }
        return adjusted.rangeView.map { Self(start: $0.lowerBound, end: $0.upperBound) }
    }
}
