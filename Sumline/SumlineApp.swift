//
//  SumlineApp.swift
//  Sumline
//
//  Created by Ariele Fumagalli on 9/14/26.
//

import SwiftUI
import AppKit

@main
struct SumlineApp: App {
    @State private var commandCenter = SumlineCommandCenter()
    @State private var rates: CurrencyRateStore
    @State private var notes: NoteStore
    @AppStorage(SumlineSettings.appearanceKey) private var appearance = "system"
    @AppStorage(SumlineSettings.menuBarIconKey) private var menuBarIcon = true
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue

    init() {
        let rates = Self.makeRateStore()
        _rates = State(initialValue: rates)
        _notes = State(initialValue: ContentView.makeNoteStore(rates: rates))
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(store: notes)
                .containerBackground(SumlineAppearance.canvas, for: .window)
                .environment(commandCenter)
                .environment(rates)
                .onAppear { SumlineSettings.apply(appearance: appearance) }
                .onChange(of: rates.current) { refreshWidget() }
                .onChange(of: precision) { refreshWidget() }
                .onChange(of: notation) { refreshWidget() }
                .task {
                    // UI tests stay offline so results are deterministic.
                    guard !ContentView.isTesting else { return }
                    await rates.refreshIfNeeded()
                }
        }
        // The sidebar and inspector can both open without growing the default window.
        .defaultSize(width: testWindowWidth ?? 1360, height: 855)
        .defaultWindowPlacement { _, _ in
            guard let width = testWindowWidth, let display = NSScreen.screens.first?.visibleFrame else {
                return WindowPlacement()
            }
            return WindowPlacement(x: display.midX - width / 2, y: display.midY - 855 / 2)
        }
        .restorationBehavior(testWindowWidth == nil ? .automatic : .disabled)
        .windowToolbarStyle(.unified)
        .commands {
            SidebarCommands()
            NoteMenuCommands()
            CommandMenu("Clipboard") {
                Group {
                    Button("Turn into Calculation", systemImage: "number") {
                        commandCenter.request(.calculation)
                    }
                    .keyboardShortcut("k", modifiers: [.command, .option])
                    Button("Add to Note", systemImage: "text.badge.plus") {
                        commandCenter.request(.note)
                    }
                    .keyboardShortcut("v", modifiers: [.command, .option])
                    Button("Explain", systemImage: "text.magnifyingglass") {
                        commandCenter.request(.explain)
                    }
                    .keyboardShortcut("e", modifiers: [.command, .option])
                    Button("Create Scenario", systemImage: "list.bullet.rectangle") {
                        commandCenter.request(.scenario)
                    }
                    .keyboardShortcut("s", modifiers: [.command, .option])
                }
                .labelStyle(.titleAndIcon)
            }
        }

        Settings {
            SumlineSettingsView()
                .environment(rates)
                .environment(notes)
        }

        MenuBarExtra(isInserted: $menuBarIcon) {
            SumlineMenuBarActions(notes: notes)
                .environment(commandCenter)
                .environment(rates)
                .labelStyle(.titleAndIcon)
        } label: {
            // The title-and-image initializer names the status item after the asset ("MenuBarSymbol").
            Image("MenuBarSymbol")
                .accessibilityLabel("Sumline")
        }
    }

    private func refreshWidget() {
        guard !ContentView.isTesting, notes.saveError == nil else { return }
        NoteWidgetPublisher.publish(notes: notes.notes, rates: rates.current, precision: precision,
                                    notation: NumberNotation(rawValue: notation) ?? .standard)
    }

    private static func makeRateStore() -> CurrencyRateStore {
        guard ContentView.isTesting else { return CurrencyRateStore() }
        let directory = URL.temporaryDirectory.appending(path: "SumlineUITestRates-\(UUID())")
        let fails = UserDefaults.standard.bool(forKey: "uiTestECBFailure")
        return CurrencyRateStore(
            cacheURL: directory.appending(path: "rates.json"),
            cryptoCacheURL: directory.appending(path: "crypto.json")
        ) { request in
            let date = Date.now.formatted(.iso8601.year().month().day().dateSeparator(.dash))
            let xml = """
            <Cube><Cube time="\(date)"><Cube currency="USD" rate="1.25"/></Cube></Cube>
            """
            let response = HTTPURLResponse(url: request.url ?? CurrencyRateStore.feedURL,
                                           statusCode: fails ? 503 : 200, httpVersion: nil, headerFields: nil)
            guard let response else { throw URLError(.badServerResponse) }
            return (Data(xml.utf8), response)
        }
    }

    private var testWindowWidth: CGFloat? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["SUMLINE_UI_TESTING"] == "1" {
            let width = UserDefaults.standard.double(forKey: "uiTestWindowWidth")
            if width > 0 { return CGFloat(width) }
        }
        #endif
        return nil
    }
}

private struct SumlineMenuBarActions: View {
    let notes: NoteStore
    @Environment(\.openWindow) private var openWindow
    @Environment(SumlineCommandCenter.self) private var commandCenter
    @Environment(CurrencyRateStore.self) private var rates
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue

    var body: some View {
        if let note = notes.selectedNote {
            Button {
                notes.select(note)
                showMainWindow(openWindow)
            } label: {
                Label { Text(verbatim: menuTitle(for: note)) } icon: {
                    Image(systemName: note.appearance?.symbol ?? "doc.text")
                }
            }
            Divider()
        }
        Button("Mini Window", systemImage: "macwindow") {
            QuickCalculationPanel.shared.show(store: notes, rates: rates) { showMainWindow(openWindow) }
        }
        Button("Turn Clipboard into Calculation", systemImage: "number") {
            perform(.calculation)
        }
        .keyboardShortcut("k", modifiers: [.command, .option])
        Button("Add Clipboard to Note", systemImage: "text.badge.plus") {
            perform(.note)
        }
        .keyboardShortcut("v", modifiers: [.command, .option])
        Button("Explain Clipboard", systemImage: "text.magnifyingglass") {
            perform(.explain)
        }
        .keyboardShortcut("e", modifiers: [.command, .option])
        Button("Create Scenario from Clipboard", systemImage: "list.bullet.rectangle") {
            perform(.scenario)
        }
        .keyboardShortcut("s", modifiers: [.command, .option])
    }

    private func menuTitle(for note: Note) -> String {
        let lines = CalculatorEngine(rates: rates.current).evaluate(document: note.text)
        let total = NoteVariables.headline(of: lines)?.formattedResult(
            precision: precision,
            notation: NumberNotation(rawValue: notation) ?? .standard
        )
        return total.map { "\(note.title)    \($0)" } ?? note.title
    }

    private func perform(_ action: SumlineClipboardAction) {
        commandCenter.request(action)
        showMainWindow(openWindow)
    }
}
