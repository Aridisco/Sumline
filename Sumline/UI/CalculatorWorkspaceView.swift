import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct CalculatorWorkspaceView: View {
    let store: NoteStore
    let templates: TemplateStore
    @Environment(SumlineCommandCenter.self) private var commandCenter
    @Environment(CurrencyRateStore.self) private var rates
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.undoManager) private var undoManager
    @State private var renaming: Note?
    @State private var renameText = ""
    @State private var deleting: Note?
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    @AppStorage(SumlineSettings.sidebarAtLaunchKey) private var sidebarAtLaunch = SumlineSettings.defaultPanelAtLaunch
    @AppStorage(SumlineSettings.lastSidebarOpenKey) private var lastSidebarOpen = false
    @AppStorage(SumlineSettings.inspectorVisibleKey) private var lastInspectorOpen = true
    @State private var showsInspector = SumlineSettings.inspectorStartsVisible()
    @State private var windowWidth: CGFloat = .infinity
    @State private var inspectorOpenedLast = true
    @State private var showingSumTools = false
    @State private var sumToolsPreview: SumToolsPreview?
    @State private var sumToolsRunning: SumTool?
    @State private var sumToolsRequest = ""
    @State private var sumToolsExplanation: String?
    @State private var sumToolsMetadata: SumlineNoteMetadata?
    @State private var sumToolsNotice: SumToolsNotice?
    /// The lines "Show which" marks in the note, until it is edited.
    @State private var sumToolsMarked: Set<Int> = []
    @State private var sumToolsAvailable = true
    @State private var sumToolsTask: Task<Void, Never>?
    @State private var sumToolsButtonFrame: CGRect = .zero
    @State private var sumToolsProgress: (line: Int, of: Int)?
    @State private var showingImporter = false
    @State private var exportFile: SumlineExportFile?
    @State private var showingGallery = false
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @State private var showingReceiptImporter = false
    @State private var receiptError: String?
    @State private var importError: String?
    @State private var clipboardError: String?
    @State private var receiptImportTask: Task<Void, Never>?
    @State private var ai = SumlineAIController()
    @State private var sheet: WorkspaceSheet?

    var body: some View {
        workspace
            .fileExporter(
                isPresented: Binding(get: { exportFile != nil }, set: { if $0 == false { exportFile = nil } }),
                document: exportFile,
                contentType: exportFile?.contentType ?? .sumlineNote,
                defaultFilename: store.selectedNote?.title ?? "Calculation"
            ) { result in
                if case let .failure(error) = result { importError = error.localizedDescription }
            }
            .sheet(isPresented: $showingGallery) {
                TemplateGalleryView(templates: templates, workspaceWidth: windowWidth) { text in
                    if let text { store.importText(text, named: "") } else { store.createNote() }
                }
            }
            .alert("Templates", isPresented: Binding(get: { templates.saveError != nil }, set: { if !$0 { templates.saveError = nil } })) {
            } message: { Text(templates.saveError ?? "") }
    }

    private var workspace: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            NotesSidebarView(store: store, onRename: startRename, onDelete: { deleting = $0 })
                // Removed here, on the sidebar column: on the split view itself the system button stays.
                .toolbar(removing: .sidebarToggle)
        } detail: {
            CalculatorDocumentView(
                note: store.selectedNote,
                onTextChange: store.updateSelected,
                onHighlightsChange: store.setHighlights,
                onExplain: { explain($0, $1, $2, context: store.selectedNote?.title ?? "") },
                onCorrect: correct,
                preview: $sumToolsPreview,
                scanningLine: sumToolsProgress?.line,
                markedLines: $sumToolsMarked,
                isLocked: sumToolsRunning != nil,
                onStopWork: stopSumTools,
                onFixLine: fixLine,
                onOpenSumTools: openSumTools,
                titleProposal: sumToolsMetadata,
                onApplyTitle: applyTitleProposal,
                onDismissTitle: { withAnimation(.easeOut(duration: 0.15)) { sumToolsMetadata = nil } },
                showsInspector: $showsInspector,
                inspectorWidth: inspectorColumnWidth
            )
            // Keeps the editor and results usable; the window grows when the sidebar opens.
            .frame(minWidth: 420)
            .background(SumlineAppearance.canvas)
            // Flat: the toolbar sits on the editor's own ground, without the glass band.
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .toolbar(removing: .sidebarToggle)
        .toolbar { toolbarContent }
        .overlay(alignment: .topLeading) {
            VStack {
                notesToggle
                    .padding(.leading, 92)
                    .padding(.top, 6)
                Spacer(minLength: 0)
            }
            .ignoresSafeArea(.container, edges: .top)
        }
        .onAppear { store.undoManager = undoManager }
        .onChange(of: undoManager) { store.undoManager = undoManager }
        .overlay(alignment: .topLeading) { sumToolsOverlay }
        .overlay(alignment: .topLeading) { explanationCard }
        .toolbar(removing: .title)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: {
            windowWidth = $0
            guard showsInspector, columnVisibility != .detailOnly, isTooNarrowForBothPanels else { return }
            if inspectorOpenedLast { columnVisibility = .detailOnly } else { showsInspector = false }
        }
        .foregroundStyle(SumlineAppearance.ink)
        // Double-clicked .sumline files arrive here; they become a new note and the file itself is never modified.
        .onOpenURL { url in
            if let id = WidgetSnapshot.noteID(from: url),
               let note = store.notes.first(where: { $0.id == id }) {
                store.select(note)
            } else if url.isFileURL {
                importNote(from: .success(url))
            }
        }
        .focusedSceneValue(\.noteCommands, NoteCommands(
            newNote: newNote,
            importNote: { showingImporter = true },
            exportNote: { export(as: .sumlineNote) },
            exportMarkdown: { export(as: .markdownText) },
            exportPDF: previewNoteReceipt,
            printNote: printNote,
            openSumTools: openSumTools,
            toggleInspector: toggleInspector,
            renameNote: store.selectedNote.map { note in { startRename(note) } },
            duplicateNote: store.selectedNote.map { note in { store.duplicate(note.id) } },
            deleteNote: store.selectedNote.map { note in { deleting = note } },
            saveAsTemplate: store.selectedNote.map { note in { saveAsTemplate(note) } }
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
            // Settings › Behavior: open by default, closed, or as it was when the app last quit.
            if sidebarAtLaunch == "open" || sidebarAtLaunch == "last" && lastSidebarOpen { columnVisibility = .all }
            consumePendingClipboardRequest()
            #if DEBUG
            // `-uiTestReceipt YES` in UI tests: the receipt sheet with fixed data, without the file picker or the model.
            if ProcessInfo.processInfo.environment["SUMLINE_UI_TESTING"] == "1", UserDefaults.standard.bool(forKey: "uiTestReceipt") {
                sheet = WorkspaceSheet(.receipt(SumlineReceipt(
                    merchant: "Café Nord", currency: "EUR", subtotal: 18.6, tax: 4.09, total: 22.69,
                    items: [.init(name: "Espresso", quantity: 2, unitPrice: 1.5, total: 3),
                            .init(name: "Croissant", quantity: 3, unitPrice: 2.2, total: 6.6),
                            .init(name: "Lunch menu", quantity: 1, unitPrice: 9, total: 9)])))
            }
            // `-uiTestProposal YES`: the proposal sheet with fixed lines, without the model.
            if ProcessInfo.processInfo.environment["SUMLINE_UI_TESTING"] == "1", UserDefaults.standard.bool(forKey: "uiTestProposal") {
                sheet = WorkspaceSheet(.proposal(SumlineProposal(
                    lines: ["discount = 5% of net", "to invoice: sum - discount"],
                    rationale: "Adds a 5% discount on the net amount and subtracts it from the total.",
                    source: .localFallback), title: "Suggestion to Review", destination: .append))
            }
            #endif
        }
        .onChange(of: columnVisibility) {
            lastSidebarOpen = columnVisibility != .detailOnly
            guard lastSidebarOpen else { return }
            inspectorOpenedLast = false
            if showsInspector, isTooNarrowForBothPanels { showsInspector = false }
        }
        // Notes and inspector together need room for the editor too; when there isn't, the newest one wins.
        .onChange(of: showsInspector) {
            lastInspectorOpen = showsInspector
            guard showsInspector else { return }
            inspectorOpenedLast = true
            if columnVisibility != .detailOnly, isTooNarrowForBothPanels { columnVisibility = .detailOnly }
        }
        // A preview belongs to the note it was made from.
        .onChange(of: store.selectedID) {
            sumToolsTask?.cancel()
            sumToolsPreview = nil
            sumToolsMarked = []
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
            case let .explanation(explanation, line, context):
                SumlineExplanationSheet(explanation: explanation, line: line, context: context)
            case let .receipt(receipt):
                SumlineReceiptSheet(receipt: receipt) { store.appendToSelected(SumlineReceiptNoteFormatter.source(for: receipt)) }
            case let .noteReceipt(receipt):
                NoteReceiptSheet(receipt: receipt)
            }
        }
        .alert("Couldn’t Get a Suggestion", isPresented: Binding(get: { ai.errorMessage != nil }, set: { if !$0 { ai.clearError() } })) {} message: { Text(ai.errorMessage ?? "") }
        .alert("Receipt Import", isPresented: Binding(get: { receiptError != nil }, set: { if !$0 { receiptError = nil } })) {} message: { Text(receiptError ?? "") }
        .alert("File", isPresented: Binding(get: { importError != nil }, set: { if !$0 { importError = nil } })) {} message: { Text(importError ?? "") }
        .alert("Saving Notes", isPresented: Binding(get: { store.saveError != nil }, set: { if !$0 { store.saveError = nil } })) {
        } message: { Text(store.saveError ?? "") }
        .alert("Clipboard", isPresented: Binding(get: { clipboardError != nil }, set: { if !$0 { clipboardError = nil } })) {} message: { Text(clipboardError ?? "") }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarSpacer(.flexible)
        if ai.isWorking {
            ToolbarItem {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel("Getting a suggestion")
            }
            .sharedBackgroundVisibility(.hidden)
        }
        ToolbarItem { toolbarActions }
        .sharedBackgroundVisibility(.hidden)
        ToolbarItem { InspectorToggle(isPresented: showsInspector, action: toggleInspector) }
        .sharedBackgroundVisibility(.hidden)
    }

    /// AppKit positions navigation toolbar items relative to the sidebar divider.
    private var notesToggle: some View {
        Button {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) {
                columnVisibility = columnVisibility == .detailOnly ? .all : .detailOnly
            }
        } label: {
            Label { Text("Notes") } icon: { SumlineIcon(name: "IconNotes", accent: columnVisibility != .detailOnly) }
        }
        .buttonStyle(SumlineToolbarButtonStyle())
        .help("Show or hide notes (⌃⌘S)")
        // The icon-only style hides the label's title, and the icon itself is hidden from VoiceOver.
        .accessibilityLabel("Notes")
        .accessibilityAddTraits(columnVisibility == .detailOnly ? [] : .isSelected)
        .accessibilityIdentifier("toggleNotes")
    }

    /// Keep the actions in the same window toolbar slots across inspector and sidebar states.
    private var toolbarActions: some View {
        HStack(spacing: 2) {
            Button(action: newNote) {
                Label { Text("New Calculation") } icon: { SumlineIcon(name: "IconNewNote") }
            }
            .buttonStyle(SumlineToolbarButtonStyle())
            .accessibilityLabel("New Calculation")
            .accessibilityIdentifier("newCalculation")
            .accessibilityInputLabels(["New Calculation", "New note", "Add calculation"])
            Button(action: toggleSumTools) {
                // The SumTools bar is always lime (sheet R02): it marks the app's one AI door.
                Label { Text("SumTools") } icon: { SumlineIcon(name: "SumTools", accent: true) }
            }
            .buttonStyle(SumlineToolbarButtonStyle(isOn: showingSumTools))
            // The count of broken lines, so SumTools can be found when it would help (sheet S2 · A).
            .overlay(alignment: .topTrailing) {
                if sumToolsNoteState.errors > 0 {
                    Text("\(sumToolsNoteState.errors)")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(SumlineAppearance.sidebar)
                        .padding(.horizontal, 3)
                        .frame(minWidth: 15, minHeight: 15)
                        .background(SumlineAppearance.error, in: Capsule())
                        .offset(x: 3, y: -3)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .help("SumTools (⌘J)")
            .accessibilityIdentifier("sumTools")
            .accessibilityValue(sumToolsNoteState.errors > 0 ? Text("\(sumToolsNoteState.errors) errors") : Text(""))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { sumToolsButtonFrame = $0 }
            Menu {
                Group {
                    Button("Import Note…", systemImage: "square.and.arrow.down") { showingImporter = true }
                    Button("Import Receipt or Document…", systemImage: "doc.viewfinder") { showingReceiptImporter = true }
                    Button("Export Note…", systemImage: "square.and.arrow.up") { export(as: .sumlineNote) }
                    Button("Export as Markdown…", systemImage: "doc.richtext") { export(as: .markdownText) }
                    Button("Export as PDF…", systemImage: "doc", action: previewNoteReceipt)
                    Button("Print…", systemImage: "printer", action: printNote)
                    if let note = store.selectedNote {
                        ShareLink(item: NoteExport.markdown(lines: evaluate(note), precision: precision), subject: Text(note.title)) {
                            Label("Share…", systemImage: "square.and.arrow.up.on.square")
                        }
                        Divider()
                        Button("Save as Template", systemImage: "square.grid.2x2") { saveAsTemplate(note) }
                    }
                }
                .labelStyle(.titleAndIcon)
            } label: {
                Label("More", image: "IconMore")
            }
            .menuStyle(.button)
            .buttonStyle(SumlineToolbarButtonStyle())
            .menuIndicator(.hidden)
            .help("More")
            .accessibilityIdentifier("moreActions")
        }
    }

    private static let inspectorWidth: CGFloat = 296

    private var inspectorColumnWidth: CGFloat {
        min(Self.inspectorWidth, max(175, windowWidth - 340))
    }

    /// Sidebar 248 + editor and results 420 + inspector 296.
    private var isTooNarrowForBothPanels: Bool {
        windowWidth < 964
    }

    private func toggleInspector() {
        if !showsInspector, isTooNarrowForBothPanels {
            inspectorOpenedLast = true
            columnVisibility = .detailOnly
        }
        showsInspector.toggle()
    }

    /// ⌘N and the toolbar button open the gallery; Blank is preselected, so Return still makes an empty note.
    private func newNote() {
        showingGallery = true
    }

    private func evaluate(_ note: Note) -> [CalculationLine] {
        CalculatorEngine(rates: rates.current).evaluate(document: note.text)
    }

    private func export(as type: UTType) {
        guard let note = store.selectedNote else { return }
        let data = switch type {
        case .markdownText: Data(NoteExport.markdown(lines: evaluate(note), precision: precision).utf8)
        default: Data(note.text.utf8)
        }
        exportFile = SumlineExportFile(data: data, contentType: type)
    }

    private func previewNoteReceipt() {
        guard let note = store.selectedNote else { return }
        sheet = WorkspaceSheet(.noteReceipt(NoteReceipt(
            note: note, lines: evaluate(note), precision: precision, notation: SumlineSettings.notation,
            ratesAreStale: rates.current.isStale
        )))
    }

    private func printNote() {
        guard let note = store.selectedNote else { return }
        NoteExport.print(lines: evaluate(note), precision: precision, title: note.title)
    }

    /// The note's `{{…}}` become the template's fields.
    private func saveAsTemplate(_ note: Note) {
        store.flush()
        templates.add(title: note.title, text: store.selectedNote?.id == note.id ? store.selectedNote?.text ?? note.text : note.text)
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
        ai.propose(request: request, document: snapshot()) { proposal in
            sheet = WorkspaceSheet(.proposal(proposal, title: "Suggestion to Review", destination: .append))
        }
    }

    /// Errors and the lines that only fail because of them, counted by the engine on the open note.
    private var sumToolsNoteState: SumToolsPanel.NoteState {
        guard let note = store.selectedNote else { return .init() }
        var state = SumToolsPanel.NoteState()
        for line in evaluate(note) {
            guard let message = line.message else { continue }
            if message.hasPrefix("Depends on") { state.dependents += 1 } else { state.errors += 1 }
        }
        return state
    }

    /// The panel hangs from the button's bottom-right corner; a click anywhere else closes it.
    @ViewBuilder
    private var sumToolsOverlay: some View {
        if showingSumTools {
            GeometryReader { proxy in
                let origin = proxy.frame(in: .global).origin
                ZStack(alignment: .topLeading) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { showingSumTools = false }
                        .accessibilityHidden(true)
                    SumToolsPanel(
                        aiAvailable: sumToolsAvailable,
                        running: sumToolsRunning,
                        progress: sumToolsProgress,
                        note: sumToolsNoteState,
                        notice: sumToolsNotice,
                        request: $sumToolsRequest,
                        onRun: { runSumTool($0) },
                        onOpenSettings: openAppleIntelligenceSettings,
                        onStop: stopSumTools,
                        onClose: { showingSumTools = false },
                        onShowWhich: showWhich
                    )
                    .offset(x: max(8, sumToolsButtonFrame.maxX - origin.x - 340 + 8), y: sumToolsButtonFrame.maxY - origin.y + 6)
                    .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.97, anchor: .topTrailing)), removal: .opacity))
                }
            }
            .ignoresSafeArea()
        }
    }

    /// Esc while a tool works: it stops, and the note stays as it is.
    private func stopSumTools() {
        sumToolsTask?.cancel()
        sumToolsTask = nil
        sumToolsRunning = nil
        sumToolsProgress = nil
        sumToolsNotice = .stopped
    }

    /// Explain's answer: a card under the button, not a rewrite (sheet S4 · J).
    @ViewBuilder
    private var explanationCard: some View {
        if let explanation = sumToolsExplanation, showingSumTools == false {
            GeometryReader { proxy in
                let origin = proxy.frame(in: .global).origin
                ZStack(alignment: .topLeading) {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { closeExplanation() }
                        .accessibilityHidden(true)
                    SumToolsExplanationCard(
                        text: explanation,
                        onCopy: {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(explanation, forType: .string)
                        },
                        onAddAsComment: {
                            let comment = explanation.components(separatedBy: .newlines)
                                .filter { $0.trimmingCharacters(in: .whitespaces).isEmpty == false }
                                .map { "// \($0)" }.joined(separator: "\n")
                            store.appendToSelected(comment)
                            closeExplanation()
                        },
                        onClose: closeExplanation
                    )
                    .offset(x: max(8, sumToolsButtonFrame.maxX - origin.x - 300 + 8), y: sumToolsButtonFrame.maxY - origin.y + 6)
                    .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .topTrailing)))
                }
            }
            .ignoresSafeArea()
        }
    }

    private func closeExplanation() {
        withAnimation(.easeOut(duration: 0.12)) { sumToolsExplanation = nil }
    }

    /// Title and tags together, as one step ⌘Z takes back.
    private func applyTitleProposal() {
        guard let metadata = sumToolsMetadata, let note = store.selectedNote else { return }
        _ = note
        store.applyMetadata(metadata)
        undoManager?.setActionName("Title & Tags")
        withAnimation(.easeOut(duration: 0.15)) { sumToolsMetadata = nil }
    }

    /// UI tests (Debug only): fixed answers instead of the model, so Explain, Title & Tags and requests can be captured.
    private static var cannedSumToolsAnswers: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "uiTestSumToolsAnswers")
        #else
        false
        #endif
    }

    private func cannedAnswer(for tool: SumTool, document: String) {
        switch tool {
        case .explain:
            sumToolsExplanation = "It adds up a four-day trip to Lisbon: flights for two, four hotel nights, three taxis and food, then splits the total between three people."
        case .titleAndTags:
            sumToolsMetadata = SumlineNoteMetadata(title: "Lisbon, 4 days for 3", summary: "", tags: ["travel", "budget"])
        case .describe:
            let lines = document.components(separatedBy: .newlines)
            sumToolsPreview = SumToolsPreview(text: (lines + ["per_person = total / 3"]).joined(separator: "\n"), changedLines: [lines.count])
            sumToolsRequest = ""
            showingSumTools = false
        case .tidyUp where Self.cannedTidyStops:
            // Tidy Up stopped on the first two results of the note, as it would if it had rewritten them.
            let withResults = CalculatorEngine(rates: rates.current).evaluate(document: document).filter { $0.result != nil }.prefix(2)
            sumToolsNotice = .resultsWouldChange(lines: withResults.map(\.id))
        default:
            sumToolsNotice = .alreadyTidy
        }
    }

    /// UI tests (Debug only): Tidy Up stops because it would change results, so "Show which" can be captured.
    private static var cannedTidyStops: Bool {
        #if DEBUG
        UserDefaults.standard.bool(forKey: "uiTestTidyStops")
        #else
        false
        #endif
    }

    private func toggleSumTools() {
        if showingSumTools { showingSumTools = false } else { openSumTools() }
    }

    private func openAppleIntelligenceSettings() {
        // shortcut: the Apple Intelligence & Siri pane's URL is undocumented; falls back to System Settings if it changes.
        let pane = URL(string: "x-apple.systempreferences:com.apple.Siri-Settings.extension")!
        if NSWorkspace.shared.open(pane) == false {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app"))
        }
    }

    private func openSumTools() {
        if sumToolsPreview == nil {
            sumToolsExplanation = nil
            sumToolsMetadata = nil
            sumToolsNotice = nil
        }
        sumToolsAvailable = SumlineAIService().availability() == .available || Self.cannedSumToolsAnswers
        withAnimation(.easeOut(duration: 0.12)) { showingSumTools = true }
    }

    /// "Show which" on Tidy Up stopped: the panel makes way and the lines whose results would change are marked in the note.
    private func showWhich(_ lines: [Int]) {
        sumToolsMarked = Set(lines)
        withAnimation(.easeOut(duration: 0.12)) { showingSumTools = false }
    }

    /// The Fix chip on an error line: that line alone, straight into review (sheet S2 · A).
    private func fixLine(_ index: Int) {
        guard sumToolsRunning == nil else { return }
        runSumTool(.fixAll, line: index)
    }

    /// `line` limits Fix All to one line; the panel stays closed, so a notice that would explain a failure opens it.
    private func runSumTool(_ tool: SumTool, line: Int? = nil) {
        guard let document = store.selectedNote?.text else { return }
        sumToolsExplanation = nil
        sumToolsMetadata = nil
        sumToolsNotice = nil
        sumToolsMarked = []
        sumToolsRunning = tool
        let request = sumToolsRequest
        sumToolsTask?.cancel()
        sumToolsTask = Task { @MainActor in
            defer {
                sumToolsRunning = nil
                sumToolsProgress = nil
                if line != nil, sumToolsNotice != nil, Task.isCancelled == false { openSumTools() }
            }
            let service = SumlineAIService()
            if Self.cannedSumToolsAnswers, tool != .fixAll {
                cannedAnswer(for: tool, document: document)
                if sumToolsExplanation != nil || sumToolsMetadata != nil { withAnimation(.easeOut(duration: 0.12)) { showingSumTools = false } }
                return
            }
            do {
                var preview: SumToolsPreview?
                switch tool {
                case .fixAll:
                    preview = try await service.fixAll(document: document, only: line.map { [$0] }) { current, count in
                        withAnimation(.easeOut(duration: 0.18)) { sumToolsProgress = (current, count) }
                    }
                    if preview == nil, let line, let note = store.selectedNote, note.text == document {
                        // Neither the rules nor the model had a fix: the engine's reason, as a suggestion to review.
                        let lines = evaluate(note)
                        if lines.indices.contains(line) { correct(lines[line], document, lines) }
                    } else if preview == nil {
                        sumToolsNotice = .nothingToFix
                    }
                case .tidyUp:
                    preview = try await service.tidyUp(document: document)
                    if preview == nil { sumToolsNotice = .alreadyTidy }
                case .explain:
                    sumToolsExplanation = try await service.explainNote(document: document)
                case .titleAndTags:
                    sumToolsMetadata = try await service.metadata(for: document)
                case .describe:
                    preview = try await service.describeChange(request, document: document)
                    if preview == nil { sumToolsNotice = .nothingToAdd } else { sumToolsRequest = "" }
                }
                guard Task.isCancelled == false else { return }
                // A preview made from an older text would overwrite your edits on Tab.
                guard store.selectedNote?.text == document else {
                    sumToolsNotice = .noteChanged(tool)
                    return
                }
                // Reviewed in the editor, so the panel makes way; Explain and Title & Tags show where they belong.
                if let preview { sumToolsPreview = preview; showingSumTools = false }
                if sumToolsExplanation != nil || sumToolsMetadata != nil {
                    withAnimation(.easeOut(duration: 0.12)) { showingSumTools = false }
                }
            } catch is CancellationError {
            } catch {
                if let stopped = error as? SumToolsError, case let .resultsChanged(lines) = stopped {
                    sumToolsNotice = .resultsWouldChange(lines: lines)
                } else {
                    sumToolsNotice = .failed(tool)
                }
            }
        }
    }

    private func explain(_ line: CalculationLine, _ text: String, _ lines: [CalculationLine], context: String) {
        ai.explain(line: line, document: snapshot(text: text, lines: lines)) { explanation in
            sheet = WorkspaceSheet(.explanation(explanation, line: line, context: context))
        }
    }

    private func startRename(_ note: Note) {
        renameText = note.title
        renaming = note
    }

    private func delete(_ note: Note) {
        store.delete(note.id)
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
            let line = CalculatorEngine(rates: rates.current).evaluate(document: text).first ?? CalculationLine(id: 0, source: text, result: nil, message: String(localized: "No calculation result is available."))
            explain(line, text, [line], context: String(localized: "Clipboard"))
        case .scenario:
            ai.propose(request: "Create a non-destructive scenario from: \(text)", document: snapshot()) { proposal in
                sheet = WorkspaceSheet(.proposal(proposal, title: "Scenario to Review", destination: .scenarioCopy))
            }
        case .calculation:
            proposeClipboardCalculation(text)
        }
    }

}

private enum ProposalDestination {
    case append
    case scenarioCopy
    case replaceLine(Int, original: String)

    var confirmTitle: LocalizedStringResource {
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
        case proposal(SumlineProposal, title: LocalizedStringResource, destination: ProposalDestination)
        case explanation(SumlineExplanation, line: CalculationLine, context: String)
        case receipt(SumlineReceipt)
        case noteReceipt(NoteReceipt)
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
