import SwiftUI

/// Actions of the focused window, so menu shortcuts act on that window only.
struct NoteCommands {
    let newNote: () -> Void
    let importNote: () -> Void
    let exportNote: () -> Void
    let exportMarkdown: () -> Void
    let exportPDF: () -> Void
    let printNote: () -> Void
    let openSumTools: () -> Void
    let toggleInspector: () -> Void
    /// nil when no note is selected, which disables the menu item.
    let renameNote: (() -> Void)?
    let duplicateNote: (() -> Void)?
    let deleteNote: (() -> Void)?
    let saveAsTemplate: (() -> Void)?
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
            Divider()
            Button("SumTools…") { noteCommands?.openSumTools() }
                .keyboardShortcut("j", modifiers: .command)
                .disabled(noteCommands == nil)
        }
        CommandGroup(replacing: .saveItem) {
            Button("Export…") { noteCommands?.exportNote() }
                .keyboardShortcut("s", modifiers: .command)
            Button("Export as Markdown…") { noteCommands?.exportMarkdown() }
                .disabled(noteCommands?.saveAsTemplate == nil)
            Button("Export as PDF…") { noteCommands?.exportPDF() }
                .disabled(noteCommands?.saveAsTemplate == nil)
            Button("Save as Template") { noteCommands?.saveAsTemplate?() }
                .disabled(noteCommands?.saveAsTemplate == nil)
            Divider()
            // Context-menu actions, reachable from the keyboard too.
            Button("Rename Note…") { noteCommands?.renameNote?() }
                .disabled(noteCommands?.renameNote == nil)
            Button("Duplicate Note") { noteCommands?.duplicateNote?() }
                .keyboardShortcut("d", modifiers: .command)
                .disabled(noteCommands?.duplicateNote == nil)
            // ⌘⌫ alone would steal "delete to line start" from the editor.
            Button("Delete Note…") { noteCommands?.deleteNote?() }
                .keyboardShortcut(.delete, modifiers: [.command, .shift])
                .disabled(noteCommands?.deleteNote == nil)
        }
        CommandGroup(replacing: .printItem) {
            Button("Print…") { noteCommands?.printNote() }
                .keyboardShortcut("p", modifiers: .command)
                .disabled(noteCommands?.saveAsTemplate == nil)
        }
        CommandGroup(after: .sidebar) {
            Button("Inspector") { noteCommands?.toggleInspector() }
                .keyboardShortcut("i", modifiers: [.command, .option])
                .disabled(noteCommands == nil)
        }
    }
}
