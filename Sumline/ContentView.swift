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
    @Environment(\.openWindow) private var openWindow
    @AppStorage(SumlineSettings.globalHotKeyKey) private var globalHotKey = true

    init() {
        if ProcessInfo.processInfo.environment["SUMLINE_UI_TESTING"] == "1" {
            let file = URL.temporaryDirectory.appending(path: "SumlineUITests-notes.json")
            try? FileManager.default.removeItem(at: file)
            _store = State(initialValue: NoteStore(fileURL: file))
        } else {
            _store = State(initialValue: NoteStore())
        }
    }

    var body: some View {
        CalculatorWorkspaceView(store: store)
            // Reuse the open window for files opened from Finder instead of spawning one per file.
            .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
            .frame(minWidth: 460, minHeight: 460)
            .background(WindowAppearanceConfigurator())
            .onChange(of: globalHotKey, initial: true) {
                GlobalHotKey.shared.onPress = { [openWindow] in
                    NSApp.activate()
                    if let window = NSApp.windows.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) {
                        window.makeKeyAndOrderFront(nil)
                    } else {
                        openWindow(id: "main")
                    }
                }
                GlobalHotKey.shared.setEnabled(globalHotKey)
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
                store.flush()
            }
    }
}

#Preview {
    ContentView()
        .environment(SumlineCommandCenter())
        .environment(CurrencyRateStore())
}
