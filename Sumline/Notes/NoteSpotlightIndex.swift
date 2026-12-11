import CoreSpotlight
import Foundation
import UniformTypeIdentifiers

/// Keeps the private on-device Spotlight index in sync with successfully saved notes.
@MainActor
final class NoteSpotlightIndex {
    private static let domain = "com.arielefumagalli.sumline.notes"
    private let index = CSSearchableIndex(name: domain)
    private var indexed: [String: Entry]?
    private var pending: [String: Entry]?
    private var isUpdating = false

    nonisolated struct Entry: Equatable {
        let identifier: String
        let title: String
        let tags: [String]

        init(note: Note) {
            identifier = note.id.uuidString
            title = note.title
            tags = note.tags
        }
    }

    func update(with notes: [Note]) {
        guard CSSearchableIndex.isIndexingAvailable() else { return }
        pending = Dictionary(notes.map { note in
            let entry = Entry(note: note)
            return (entry.identifier, entry)
        }, uniquingKeysWith: { first, _ in first })
        guard !isUpdating else { return }
        isUpdating = true
        Task { await updatePendingEntries() }
    }

    private func updatePendingEntries() async {
        while let entries = pending {
            pending = nil
            do {
                if let indexed {
                    let removed = indexed.keys.filter { entries[$0] == nil }
                    if !removed.isEmpty { try await index.deleteSearchableItems(withIdentifiers: removed) }
                } else {
                    // Reconcile on launch, including deletions that may have outlived the previous process.
                    try await index.deleteSearchableItems(withDomainIdentifiers: [Self.domain])
                }
                let changed = entries.values.filter { indexed?[$0.identifier] != $0 }
                if !changed.isEmpty { try await index.indexSearchableItems(changed.map(Self.searchableItem)) }
                indexed = entries
            } catch {
                // Retry a full reconciliation on the next save.
                indexed = nil
            }
        }
        isUpdating = false
    }

    static func searchableItem(_ entry: Entry) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .text)
        attributes.title = entry.title
        attributes.keywords = entry.tags
        let item = CSSearchableItem(uniqueIdentifier: entry.identifier, domainIdentifier: domain, attributeSet: attributes)
        item.expirationDate = .distantFuture
        return item
    }

    static func noteID(from activity: NSUserActivity) -> UUID? {
        guard activity.activityType == CSSearchableItemActionType,
              let identifier = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String else { return nil }
        return UUID(uuidString: identifier)
    }
}
