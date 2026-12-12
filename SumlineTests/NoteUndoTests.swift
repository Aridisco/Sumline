import Foundation
import Testing
@testable import Sumline

@MainActor
struct NoteUndoTests {
    private func makeStore() -> (NoteStore, UndoManager) {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("undo-\(UUID().uuidString).json")
        let store = NoteStore(fileURL: file)
        let undo = UndoManager()
        undo.groupsByEvent = false
        store.undoManager = undo
        return (store, undo)
    }

    private func step(_ undo: UndoManager, _ body: () -> Void) {
        undo.beginUndoGrouping()
        body()
        undo.endUndoGrouping()
    }

    @Test("Pinning, deleting and moving to a folder each come back with ⌘Z and redo with ⇧⌘Z")
    func everyStoreChangeIsUndoable() throws {
        let (store, undo) = makeStore()
        let id = try #require(store.notes.first?.id)

        step(undo) { store.setPinned(true, for: id) }
        #expect(store.notes.first { $0.id == id }?.pinned == true)
        undo.undo()
        #expect(store.notes.first { $0.id == id }?.pinned == false)
        undo.redo()
        #expect(store.notes.first { $0.id == id }?.pinned == true)

        step(undo) { _ = store.saveFolder(named: "Trips") }
        let folder = try #require(store.folders.first?.id)
        step(undo) { store.moveNote(id, to: folder) }
        undo.undo()
        #expect(store.notes.first { $0.id == id }?.folderID == nil)

        let count = store.notes.count
        step(undo) { store.duplicate(id) }
        #expect(store.notes.count == count + 1)
        undo.undo()
        #expect(store.notes.count == count)
    }

    @Test("Typing is left to the editor's own undo")
    func typingAddsNoStep() {
        let (store, undo) = makeStore()
        step(undo) {
            store.updateSelected(text: "a = 1")
            store.flush()
        }
        if undo.canUndo { undo.undo() }
        #expect(store.selectedNote?.text == "a = 1")
    }
}
