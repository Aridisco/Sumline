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
    @State private var rates = CurrencyRateStore()
    @AppStorage(SumlineSettings.appearanceKey) private var appearance = "system"
    @AppStorage(SumlineSettings.menuBarIconKey) private var menuBarIcon = true

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .containerBackground(SumlineAppearance.canvas, for: .window)
                .environment(commandCenter)
                .environment(rates)
                .onAppear { SumlineSettings.apply(appearance: appearance) }
                .task {
                    // UI tests stay offline so results are deterministic.
                    guard ProcessInfo.processInfo.environment["SUMLINE_UI_TESTING"] != "1" else { return }
                    await rates.refreshIfNeeded()
                }
        }
        .defaultSize(width: 1360, height: 855) // ≥ sidebar 248 + detail min 420 + inspector 280 (948), so opening the sidebar never has to grow the window mid-animation
        .windowToolbarStyle(.unified)
        .commands {
            SidebarCommands()
            NoteMenuCommands()
            CommandMenu("Clipboard") {
                Button("Turn into Calculation") {
                    commandCenter.request(.calculation)
                }
                .keyboardShortcut("k", modifiers: [.command, .option])
                Button("Add to Note") {
                    commandCenter.request(.note)
                }
                .keyboardShortcut("v", modifiers: [.command, .option])
                Button("Explain") {
                    commandCenter.request(.explain)
                }
                .keyboardShortcut("e", modifiers: [.command, .option])
                Button("Create Scenario") {
                    commandCenter.request(.scenario)
                }
                .keyboardShortcut("s", modifiers: [.command, .option])
            }
        }

        Settings {
            SumlineSettingsView()
                .environment(rates)
        }

        MenuBarExtra("Sumline", systemImage: "function", isInserted: $menuBarIcon) {
            SumlineMenuBarActions()
                .environment(commandCenter)
        }
    }
}

private struct SumlineMenuBarActions: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(SumlineCommandCenter.self) private var commandCenter

    var body: some View {
        Button("Turn Clipboard into Calculation", systemImage: "text.badge.plus") {
            perform(.calculation)
        }
        .keyboardShortcut("k", modifiers: [.command, .option])
        Button("Add Clipboard to Note", systemImage: "note.text") {
            perform(.note)
        }
        .keyboardShortcut("v", modifiers: [.command, .option])
        Button("Explain Clipboard", systemImage: "text.magnifyingglass") {
            perform(.explain)
        }
        .keyboardShortcut("e", modifiers: [.command, .option])
        Button("Create Scenario from Clipboard", systemImage: "arrow.triangle.branch") {
            perform(.scenario)
        }
        .keyboardShortcut("s", modifiers: [.command, .option])
    }

    private func perform(_ action: SumlineClipboardAction) {
        commandCenter.request(action)
        openWindow(id: "main")
        NSApplication.shared.activate()
    }
}
