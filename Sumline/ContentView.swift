//
//  ContentView.swift
//  Sumline
//
//  Created by Ariele Fumagalli on 9/14/26.
//

import AppKit
import CoreSpotlight
import SwiftUI

struct ContentView: View {
    let store: NoteStore
    @State private var templates: TemplateStore
    @Environment(\.openWindow) private var openWindow
    @Environment(CurrencyRateStore.self) private var rates
    @AppStorage(SumlineSettings.globalHotKeyKey) private var globalHotKey = true

    init(store: NoteStore) {
        self.store = store
        if Self.isTesting {
            let templatesFile = URL.temporaryDirectory.appending(path: "SumlineUITests-templates.json")
            try? FileManager.default.removeItem(at: templatesFile)
            _templates = State(initialValue: TemplateStore(fileURL: templatesFile))
        } else {
            _templates = State(initialValue: TemplateStore())
        }
    }

    static var isTesting: Bool {
        let environment = ProcessInfo.processInfo.environment
        return environment["SUMLINE_UI_TESTING"] == "1" || environment["XCTestConfigurationFilePath"] != nil
    }

    static func makeNoteStore(rates: CurrencyRateStore) -> NoteStore {
        guard isTesting else {
            let spotlight = NoteSpotlightIndex()
            return NoteStore(selectionDefaults: .standard) { notes in
                spotlight.update(with: notes)
                NoteWidgetPublisher.publish(
                    notes: notes, rates: rates.current,
                    precision: UserDefaults.standard.object(forKey: SumlineSettings.precisionKey) as? Int ?? SumlineSettings.defaultPrecision,
                    notation: SumlineSettings.notation
                )
            }
        }
        let file = URL.temporaryDirectory.appending(path: "SumlineUITests-\(UUID()).json")
        let store = NoteStore(fileURL: file)
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "uiTestOrganizedNotes") {
            store.importText("10 EUR", named: "Tagged budget")
            store.applyMetadata(.init(title: "Tagged budget", summary: "", tags: ["Budget"]))
            store.importText("20 EUR", named: "Plain note")
        }
        #endif
        return store
    }

    var body: some View {
        CalculatorWorkspaceView(store: store, templates: templates)
            // Reuse the open window for files opened from Finder instead of spawning one per file.
            .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
            .onContinueUserActivity(CSSearchableItemActionType) { activity in
                guard let id = NoteSpotlightIndex.noteID(from: activity),
                      let note = store.notes.first(where: { $0.id == id }) else { return }
                store.select(note)
                showMainWindow(openWindow)
            }
            .frame(minWidth: 460, minHeight: 460)
            .onChange(of: globalHotKey, initial: true) {
                GlobalHotKey.shared.onPress = {
                    QuickCalculationPanel.shared.show(store: store, rates: rates) { showMainWindow(openWindow) }
                }
                GlobalHotKey.shared.setEnabled(globalHotKey)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                store.flush()
            }
    }
}

/// Brings the open main window to the front, opening one only when there is none.
func showMainWindow(_ openWindow: OpenWindowAction) {
    NSApp.activate()
    if let window = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) {
        window.makeKeyAndOrderFront(nil)
    } else {
        openWindow(id: "main")
    }
}

#Preview {
    ContentView(store: NoteStore())
        .environment(SumlineCommandCenter())
        .environment(CurrencyRateStore())
}
