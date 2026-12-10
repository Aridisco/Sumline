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
        // The sidebar and inspector can both open without growing the default window.
        .defaultSize(width: testWindowWidth ?? 1360, height: 855)
        .restorationBehavior(testWindowWidth == nil ? .automatic : .disabled)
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

        MenuBarExtra(isInserted: $menuBarIcon) {
            SumlineMenuBarActions()
                .environment(commandCenter)
        } label: {
            // The title-and-image initializer names the status item after the asset ("MenuBarSymbol").
            Image("MenuBarSymbol")
                .accessibilityLabel("Sumline")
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
    @Environment(\.openWindow) private var openWindow
    @Environment(SumlineCommandCenter.self) private var commandCenter

    var body: some View {
        Button("Turn Clipboard into Calculation") {
            perform(.calculation)
        }
        .keyboardShortcut("k", modifiers: [.command, .option])
        Button("Add Clipboard to Note") {
            perform(.note)
        }
        .keyboardShortcut("v", modifiers: [.command, .option])
        Button("Explain Clipboard") {
            perform(.explain)
        }
        .keyboardShortcut("e", modifiers: [.command, .option])
        Button("Create Scenario from Clipboard") {
            perform(.scenario)
        }
        .keyboardShortcut("s", modifiers: [.command, .option])
    }

    private func perform(_ action: SumlineClipboardAction) {
        commandCenter.request(action)
        showMainWindow(openWindow)
    }
}
