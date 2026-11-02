import SwiftUI

/// Actions of the focused window, so menu shortcuts act on that window only.
struct NoteCommands {
    let newNote: () -> Void
    let importNote: () -> Void
    let exportNote: () -> Void
}

/// Actions of the focused editor.
struct DocumentCommands {
    let copyLineResult: () -> Void
    let copyAll: () -> Void
}

extension FocusedValues {
    @Entry var noteCommands: NoteCommands?
    @Entry var documentCommands: DocumentCommands?
}

struct NoteMenuCommands: Commands {
    @FocusedValue(\.noteCommands) private var noteCommands
    @FocusedValue(\.documentCommands) private var documentCommands

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Note") { noteCommands?.newNote() }
                .keyboardShortcut("n", modifiers: .command)
            Button("Open…") { noteCommands?.importNote() }
                .keyboardShortcut("o", modifiers: .command)
        }
        CommandGroup(after: .pasteboard) {
            Button("Copy Line Result") { documentCommands?.copyLineResult() }
                .keyboardShortcut("c", modifiers: [.command, .shift])
            Button("Copy All with Results") { documentCommands?.copyAll() }
                .keyboardShortcut("c", modifiers: [.command, .option])
        }
        CommandGroup(replacing: .saveItem) {
            Button("Export…") { noteCommands?.exportNote() }
                .keyboardShortcut("s", modifiers: .command)
        }
    }
}
