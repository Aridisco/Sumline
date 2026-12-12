import AppKit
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
            Group {
                Button("New Note", systemImage: "plus") { noteCommands?.newNote() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Open…", systemImage: "folder") { noteCommands?.importNote() }
                    .keyboardShortcut("o", modifiers: .command)
            }
            .labelStyle(.titleAndIcon)
        }
        CommandGroup(after: .pasteboard) {
            Group {
                Button("Copy Line Result", systemImage: "doc.on.doc") { documentCommands?.copyLineResult() }
                    .keyboardShortcut("c", modifiers: [.command, .shift])
                Button("Copy All with Results", systemImage: "list.clipboard") { documentCommands?.copyAll() }
                    .keyboardShortcut("c", modifiers: [.command, .option])
                Button("Highlight", systemImage: "highlighter") {
                    NSApp.sendAction(#selector(PredictiveTextView.toggleManualHighlight(_:)), to: nil, from: nil)
                }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(documentCommands == nil)
                Divider()
                Button("SumTools…", systemImage: "sparkles") { noteCommands?.openSumTools() }
                    .keyboardShortcut("j", modifiers: .command)
                    .disabled(noteCommands == nil)
            }
            .labelStyle(.titleAndIcon)
        }
        CommandGroup(replacing: .saveItem) {
            Group {
                Button("Export…", systemImage: "square.and.arrow.up") { noteCommands?.exportNote() }
                    .keyboardShortcut("s", modifiers: .command)
                Button("Export as Markdown…", systemImage: "doc.richtext") { noteCommands?.exportMarkdown() }
                    .disabled(noteCommands?.saveAsTemplate == nil)
                Button("Export as PDF…", systemImage: "doc") { noteCommands?.exportPDF() }
                    .disabled(noteCommands?.saveAsTemplate == nil)
                Button("Save as Template", systemImage: "square.grid.2x2") { noteCommands?.saveAsTemplate?() }
                    .disabled(noteCommands?.saveAsTemplate == nil)
                Divider()
                // Context-menu actions, reachable from the keyboard too.
                Button("Rename Note…", systemImage: "pencil") { noteCommands?.renameNote?() }
                    .disabled(noteCommands?.renameNote == nil)
                Button("Duplicate Note", systemImage: "plus.square.on.square") { noteCommands?.duplicateNote?() }
                    .keyboardShortcut("d", modifiers: .command)
                    .disabled(noteCommands?.duplicateNote == nil)
                // ⌘⌫ alone would steal "delete to line start" from the editor.
                Button("Delete Note…", systemImage: "trash") { noteCommands?.deleteNote?() }
                    .keyboardShortcut(.delete, modifiers: [.command, .shift])
                    .disabled(noteCommands?.deleteNote == nil)
            }
            .labelStyle(.titleAndIcon)
        }
        CommandGroup(replacing: .printItem) {
            Group {
                Button("Print…", systemImage: "printer") { noteCommands?.printNote() }
                    .keyboardShortcut("p", modifiers: .command)
                    .disabled(noteCommands?.saveAsTemplate == nil)
            }
            .labelStyle(.titleAndIcon)
        }
        CommandGroup(after: .sidebar) {
            Group {
                Button("Inspector", systemImage: "sidebar.right") { noteCommands?.toggleInspector() }
                    .keyboardShortcut("i", modifiers: [.command, .option])
                    .disabled(noteCommands == nil)
            }
            .labelStyle(.titleAndIcon)
        }
    }
}
