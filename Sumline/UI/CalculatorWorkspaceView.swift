import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct CalculatorWorkspaceView: View {
    let store: NoteStore
    @Environment(SumlineCommandCenter.self) private var commandCenter
    @Environment(CurrencyRateStore.self) private var rates
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.undoManager) private var undoManager
    @State private var renaming: Note?
    @State private var renameText = ""
    @State private var deleting: Note?
    @State private var showingSidebar = false
    @State private var showingImporter = false
    @State private var showingExporter = false
    @State private var showingReceiptImporter = false
    @State private var receiptError: String?
    @State private var importError: String?
    @State private var clipboardError: String?
    @State private var receiptImportTask: Task<Void, Never>?
    @State private var ai = SumlineAIController()
    @State private var workflow: SumlineWorkflow = .budget
    @State private var sheet: WorkspaceSheet?

    var body: some View {
        HStack(spacing: 0) {
            if showingSidebar {
                NotesSidebarView(
                    store: store,
                    onToggleSidebar: toggleSidebar,
                    onRename: startRename,
                    onDelete: { deleting = $0 }
                )
                    .transition(sidebarTransition)
            }

            VStack(spacing: 0) {
                SumlineWindowChromeView(
                    showingSidebar: showingSidebar,
                    isAIWorking: ai.isWorking,
                    workflow: $workflow,
                    onToggleSidebar: toggleSidebar,
                    onNewCalculation: store.createNote,
                    onImport: { showingImporter = true },
                    onImportReceipt: { showingReceiptImporter = true },
                    onAnalyzeNote: analyzeNote,
                    onExport: { showingExporter = true }
                )

                CalculatorDocumentView(
                    note: store.selectedNote,
                    onTextChange: store.updateSelected,
                    onExplain: explain,
                    onCorrect: correct
                )
            }
        }
        // Sidebar (248) + a usable editor and results column; the window grows to fit when the sidebar opens.
        .frame(minWidth: showingSidebar ? 720 : 460)
        .background(SumlineAppearance.canvas)
        .foregroundStyle(SumlineAppearance.ink)
        .ignoresSafeArea()
        // Double-clicked .sumline files arrive here; they become a new note and the file itself is never modified.
        .onOpenURL { url in importNote(from: .success(url)) }
        .focusedSceneValue(\.noteCommands, NoteCommands(
            newNote: store.createNote,
            importNote: { showingImporter = true },
            exportNote: { showingExporter = true },
            renameNote: store.selectedNote.map { note in { startRename(note) } },
            duplicateNote: store.selectedNote.map { note in { store.duplicate(note.id) } },
            deleteNote: store.selectedNote.map { note in { deleting = note } }
        ))
        .alert("Rename Note", isPresented: Binding(get: { renaming != nil }, set: { if $0 == false { renaming = nil } })) {
            TextField("Title", text: $renameText)
            Button("Rename") {
                if let renaming { store.rename(renaming.id, to: renameText) }
            }
            .keyboardShortcut(.defaultAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Leave empty to use the note’s first line.")
        }
        .confirmationDialog(
            "Delete “\(deleting?.title ?? "")”?",
            isPresented: Binding(get: { deleting != nil }, set: { if $0 == false { deleting = nil } }),
            presenting: deleting
        ) { note in
            Button("Delete", role: .destructive) { delete(note) }
        } message: { _ in
            Text("You can undo this with ⌘Z.")
        }
        .onAppear {
            consumePendingClipboardRequest()
        }
        .onChange(of: commandCenter.pendingClipboardRequest?.id) {
            consumePendingClipboardRequest()
        }
        .onDisappear {
            receiptImportTask?.cancel()
            ai.cancel()
        }
        .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.sumlineNote, .numi, .plainText]) { result in
            importNote(from: result)
        }
        .fileExporter(
            isPresented: $showingExporter,
            document: SumlineTextDocument(text: store.selectedNote?.text ?? ""),
            contentType: .sumlineNote,
            defaultFilename: store.selectedNote?.title ?? "Calculation"
        ) { result in
            if case let .failure(error) = result { importError = error.localizedDescription }
        }
        .fileImporter(isPresented: $showingReceiptImporter, allowedContentTypes: [.image, .pdf]) { result in
            importReceipt(from: result)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet.kind {
            case let .proposal(proposal, title, destination):
                SumlineProposalSheet(
                    title: title,
                    proposal: proposal,
                    confirmTitle: destination.confirmTitle
                ) {
                    switch destination {
                    case .append: store.appendToSelected(proposal.lines.joined(separator: "\n"))
                    case .scenarioCopy: store.createScenario(lines: proposal.lines)
                    case let .replaceLine(index, original): replaceLine(index, original: original, with: proposal.lines)
                    }
                }
            case let .explanation(explanation):
                SumlineExplanationSheet(explanation: explanation)
            case let .receipt(receipt):
                SumlineReceiptSheet(receipt: receipt) { store.appendToSelected(SumlineReceiptNoteFormatter.source(for: receipt)) }
            case let .metadata(metadata):
                SumlineMetadataSheet(metadata: metadata) { store.applyMetadata(metadata) }
            }
        }
        .alert("Sumline Assistant", isPresented: Binding(get: { ai.errorMessage != nil }, set: { if !$0 { ai.clearError() } })) {} message: { Text(ai.errorMessage ?? "") }
        .alert("Receipt Import", isPresented: Binding(get: { receiptError != nil }, set: { if !$0 { receiptError = nil } })) {} message: { Text(receiptError ?? "") }
        .alert("File", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {} message: { Text(importError ?? "") }
        .alert("Saving Notes", isPresented: Binding(get: { store.saveError != nil }, set: { if !$0 { store.saveError = nil } })) {
        } message: { Text(store.saveError ?? "") }
        .alert("Clipboard", isPresented: Binding(get: { clipboardError != nil }, set: { if !$0 { clipboardError = nil } })) {} message: { Text(clipboardError ?? "") }
    }

    private func toggleSidebar() {
        // A content min-size change does not resize an open window, so make room for the sidebar explicitly.
        if showingSidebar == false,
           let window = NSApp.keyWindow ?? NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }),
           window.frame.width < 720 {
            var frame = window.frame
            frame.size.width = 720
            window.setFrame(frame, display: true, animate: reduceMotion == false)
        }
        withAnimation(reduceMotion ? .easeOut(duration: 0.16) : .smooth(duration: 0.32), {
            showingSidebar.toggle()
        })
    }

    private func importNote(from result: Result<URL, Error>) {
        switch result {
        case let .success(url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                // CRLF would count as two lines for the engine but one for the editor, misaligning results.
                let text = try String(contentsOf: url, encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
                store.importText(text, named: url.deletingPathExtension().lastPathComponent)
            } catch {
                importError = error.localizedDescription
            }
        case let .failure(error as CocoaError) where error.code == .userCancelled:
            break
        case let .failure(error):
            importError = error.localizedDescription
        }
    }

    private func importReceipt(from result: Result<URL, Error>) {
        guard case let .success(url) = result else {
            if case let .failure(error as CocoaError) = result, error.code != .userCancelled {
                receiptError = error.localizedDescription
            }
            return
        }
        receiptImportTask?.cancel()
        receiptImportTask = Task {
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                sheet = WorkspaceSheet(.receipt(try await SumlineReceiptService().extract(from: url)))
            } catch is CancellationError {
            } catch { receiptError = error.localizedDescription }
            receiptImportTask = nil
        }
    }

    private func snapshot(text: String? = nil, lines: [CalculationLine]? = nil) -> SumlineDocumentSnapshot {
        let source = text ?? store.selectedNote?.text ?? ""
        return SumlineDocumentSnapshot(text: source, lines: lines ?? CalculatorEngine(rates: rates.current).evaluate(document: source), noteTitle: store.selectedNote?.title ?? "")
    }

    private func proposeClipboardCalculation(_ request: String) {
        let request = request.trimmingCharacters(in: .whitespacesAndNewlines)
        guard request.isEmpty == false else { return }
        ai.propose(request: request, workflow: workflow, document: snapshot()) { proposal in
            sheet = WorkspaceSheet(.proposal(proposal, title: "Suggestion to Review", destination: .append))
        }
    }

    private func analyzeNote() {
        guard let note = store.selectedNote else { return }
        ai.generateMetadata(for: note.text) { metadata in sheet = WorkspaceSheet(.metadata(metadata)) }
    }

    private func explain(_ line: CalculationLine, _ text: String, _ lines: [CalculationLine]) {
        ai.explain(line: line, document: snapshot(text: text, lines: lines)) { explanation in sheet = WorkspaceSheet(.explanation(explanation)) }
    }

    private func startRename(_ note: Note) {
        renameText = note.title
        renaming = note
    }

    private func delete(_ note: Note) {
        guard let removed = store.delete(note.id) else { return }
        undoManager?.registerUndo(withTarget: store) { store in
            store.restore(removed.note, at: removed.index)
        }
        undoManager?.setActionName("Delete Note")
    }

    private func correct(_ line: CalculationLine, _ text: String, _ lines: [CalculationLine]) {
        ai.correct(line: line, document: snapshot(text: text, lines: lines)) { proposal in
            sheet = WorkspaceSheet(.proposal(proposal, title: "Suggested Fix", destination: .replaceLine(line.id, original: line.source)))
        }
    }

    /// A fix replaces the broken line; if the note changed meanwhile and that line is gone, it is appended instead.
    private func replaceLine(_ index: Int, original: String, with replacement: [String]) {
        var lines = (store.selectedNote?.text ?? "").components(separatedBy: .newlines)
        guard lines.indices.contains(index), lines[index] == original else {
            return store.appendToSelected(replacement.joined(separator: "\n"))
        }
        lines.replaceSubrange(index...index, with: replacement)
        store.updateSelected(text: lines.joined(separator: "\n"))
    }

    private func consumePendingClipboardRequest() {
        guard let request = commandCenter.pendingClipboardRequest else { return }
        commandCenter.consume(request)
        handleClipboard(action: request.action)
    }

    private func handleClipboard(action: SumlineClipboardAction) {
        guard let text = NSPasteboard.general.string(forType: .string), text.isEmpty == false else {
            clipboardError = "The clipboard has no usable text."
            return
        }
        switch action {
        case .note: store.appendToSelected(text)
        case .explain:
            let line = CalculatorEngine(rates: rates.current).evaluate(document: text).first ?? CalculationLine(id: 0, source: text, result: nil, message: "Nessun risultato deterministico disponibile.")
            explain(line, text, [line])
        case .scenario:
            ai.propose(request: "Create a non-destructive scenario from: \(text)", workflow: workflow, document: snapshot()) { proposal in
                sheet = WorkspaceSheet(.proposal(proposal, title: "Scenario to Review", destination: .scenarioCopy))
            }
        case .calculation:
            proposeClipboardCalculation(text)
        }
    }

    private var sidebarTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .move(edge: .leading).combined(with: .opacity)
    }
}

private enum ProposalDestination {
    case append
    case scenarioCopy
    case replaceLine(Int, original: String)

    var confirmTitle: String {
        switch self {
        case .append: "Insert"
        case .scenarioCopy: "Create Scenario"
        case .replaceLine: "Replace Line"
        }
    }
}

/// The one sheet the workspace can show at a time.
private struct WorkspaceSheet: Identifiable {
    enum Kind {
        case proposal(SumlineProposal, title: String, destination: ProposalDestination)
        case explanation(SumlineExplanation)
        case receipt(SumlineReceipt)
        case metadata(SumlineNoteMetadata)
    }

    let id = UUID()
    let kind: Kind

    init(_ kind: Kind) { self.kind = kind }
}

nonisolated enum SumlineReceiptNoteFormatter {
    static func source(for receipt: SumlineReceipt) -> String {
        let merchant = singleLine(receipt.merchant).replacingOccurrences(of: "#", with: "")
        var lines = ["# \(merchant.isEmpty ? "Imported Document" : merchant)"]
        guard let currency = UnitIdentifier.parse(receipt.currency)?.displayName else {
            lines.append("// Unrecognized currency: \(singleLine(receipt.currency))")
            lines += receipt.items.map { "// \(singleLine($0.name))" }
            return lines.joined(separator: "\n")
        }
        lines += receipt.items.map { item in
            let name = singleLine(item.name).replacingOccurrences(of: ":", with: " ")
            if let total = item.total {
                return "\(name): \(total) \(currency)"
            }
            if let quantity = item.quantity, let unitPrice = item.unitPrice {
                return "\(name): \(quantity) * \(unitPrice) \(currency)"
            }
            if let unitPrice = item.unitPrice {
                return "\(name): \(unitPrice) \(currency)"
            }
            return "// \(name)"
        }
        if let subtotal = receipt.subtotal { lines.append("Subtotal: \(subtotal) \(currency)") }
        if let tax = receipt.tax { lines.append("Tax: \(tax) \(currency)") }
        if let total = receipt.total { lines.append("Total: \(total) \(currency)") }
        return lines.joined(separator: "\n")
    }

    private static func singleLine(_ value: String) -> String {
        value.components(separatedBy: .newlines).joined(separator: " ")
            .replacingOccurrences(of: "\t", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }
}
