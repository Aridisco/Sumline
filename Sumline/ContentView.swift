//
//  ContentView.swift
//  Sumline
//
//  Created by Ariele Fumagalli on 9/14/26.
//

import AppKit
import SwiftUI

struct ContentView: View {
    @State private var store: NoteStore
    @State private var templates: TemplateStore
    @Environment(\.openWindow) private var openWindow
    @AppStorage(SumlineSettings.globalHotKeyKey) private var globalHotKey = true

    init() {
        // Unit tests run inside the app too: never let a test run read or overwrite the real notes file,
        // which a Sumline window open at the same time would also be saving.
        let environment = ProcessInfo.processInfo.environment
        if environment["SUMLINE_UI_TESTING"] == "1" || environment["XCTestConfigurationFilePath"] != nil {
            let file = URL.temporaryDirectory.appending(path: "SumlineUITests-notes.json")
            let templatesFile = URL.temporaryDirectory.appending(path: "SumlineUITests-templates.json")
            try? FileManager.default.removeItem(at: file)
            try? FileManager.default.removeItem(at: templatesFile)
            _store = State(initialValue: NoteStore(fileURL: file))
            _templates = State(initialValue: TemplateStore(fileURL: templatesFile))
        } else {
            _store = State(initialValue: NoteStore())
            _templates = State(initialValue: TemplateStore())
        }
    }

    var body: some View {
        CalculatorWorkspaceView(store: store, templates: templates)
            // Reuse the open window for files opened from Finder instead of spawning one per file.
            .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
            .frame(minWidth: 460, minHeight: 460)
            .onChange(of: globalHotKey, initial: true) {
                GlobalHotKey.shared.onPress = { [openWindow] in showMainWindow(openWindow) }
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
    ContentView()
        .environment(SumlineCommandCenter())
        .environment(CurrencyRateStore())
}
