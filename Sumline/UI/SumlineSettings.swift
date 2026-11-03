import AppKit
import SwiftUI

/// UserDefaults keys and defaults shared by @AppStorage readers. Defaults keep the app's original behavior.
enum SumlineSettings {
    static let precisionKey = "precision"
    static let fontSizeKey = "fontSize"
    static let appearanceKey = "appearance"
    static let globalHotKeyKey = "globalHotKey"
    static let defaultPrecision = 4
    static let defaultFontSize = 13.0

    // AI
    static let aiEnabledKey = "aiEnabled"
    static let inlineSuggestionsKey = "inlineSuggestions"
    /// "aiAndRules" or "rules".
    static let inlineSourceKey = "inlineSource"
    static let unitRewritesKey = "unitRewrites"
    static let suggestionDelayKey = "suggestionDelay"
    static let defaultSuggestionDelay = 0.34
    /// "terracotta" or "multicolor": the wave SumTools plays on applied changes.
    static let sumToolsEffectKey = "sumToolsEffect"

    // Behavior
    /// "closed", "open" or "last".
    static let sidebarAtLaunchKey = "sidebarAtLaunch"
    static let lastSidebarOpenKey = "lastSidebarOpen"
    static let menuBarIconKey = "menuBarIcon"
    static let errorHighlightKey = "errorHighlight"
    static let errorBarKey = "errorBar"
    static let animationsKey = "animations"

    /// Read outside SwiftUI views (the AI service); a missing value means the default, on.
    nonisolated static var isAIEnabled: Bool { UserDefaults.standard.object(forKey: aiEnabledKey) as? Bool ?? true }

    static func apply(appearance: String) {
        NSApp.appearance = switch appearance {
        case "light": NSAppearance(named: .aqua)
        case "dark": NSAppearance(named: .darkAqua)
        default: nil
        }
    }
}

struct SumlineSettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettings() }
            Tab("AI", systemImage: "text.badge.plus") { AISettings() }
            Tab("Behavior", systemImage: "slider.horizontal.3") { BehaviorSettings() }
        }
        .frame(width: 460)
    }
}

private struct GeneralSettings: View {
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @AppStorage(SumlineSettings.appearanceKey) private var appearance = "system"
    @Environment(CurrencyRateStore.self) private var rates

    var body: some View {
        Form {
            Picker("Appearance", selection: $appearance) {
                Text("System").tag("system")
                Text("Light").tag("light")
                Text("Dark").tag("dark")
            }
            Stepper("Decimal places: \(precision)", value: $precision, in: 0...10)
            Stepper("Font size: \(Int(fontSize)) pt", value: $fontSize, in: 10...24)
            LabeledContent("Exchange rates", value: rates.current.summary)
        }
        .settingsFormStyle()
        .onChange(of: appearance) { SumlineSettings.apply(appearance: appearance) }
    }
}

private struct AISettings: View {
    @AppStorage(SumlineSettings.aiEnabledKey) private var aiEnabled = true
    @AppStorage(SumlineSettings.inlineSuggestionsKey) private var inlineSuggestions = true
    @AppStorage(SumlineSettings.inlineSourceKey) private var inlineSource = "aiAndRules"
    @AppStorage(SumlineSettings.unitRewritesKey) private var unitRewrites = true
    @AppStorage(SumlineSettings.suggestionDelayKey) private var delay = SumlineSettings.defaultSuggestionDelay
    @AppStorage(SumlineSettings.sumToolsEffectKey) private var effect = "terracotta"
    @State private var effectPreviewStart: Date?

    var body: some View {
        Form {
            Section {
                Toggle("Use Apple Intelligence", isOn: $aiEnabled)
            } footer: {
                Text("When off, fixes and suggestions come only from Sumline’s own rules.")
            }
            Section("Inline suggestions") {
                Toggle("Show gray suggestions (Tab to accept)", isOn: $inlineSuggestions)
                Picker("Suggestions from", selection: $inlineSource) {
                    Text("Apple Intelligence and rules").tag("aiAndRules")
                    Text("Rules only").tag("rules")
                }
                .disabled(inlineSuggestions == false || aiEnabled == false)
                Toggle("Suggest fixes for odd units, like km·EUR", isOn: $unitRewrites)
                    .disabled(inlineSuggestions == false)
                LabeledContent("Wait before suggesting") {
                    HStack {
                        Slider(value: $delay, in: 0.1...2, step: 0.05)
                            .frame(width: 160)
                            .accessibilityValue("\(delay.formatted(.number.precision(.fractionLength(2)))) seconds")
                        Text("\(delay.formatted(.number.precision(.fractionLength(2)))) s")
                            .monospacedDigit()
                            .frame(width: 48, alignment: .trailing)
                    }
                }
                .disabled(inlineSuggestions == false)
            }
            Section("SumTools") {
                Picker("Effect when applying", selection: $effect) {
                    Text("Terracotta").tag("terracotta")
                    Text("Multicolor").tag("multicolor")
                }
                HStack {
                    Text("total = hotel + fuel")
                        .monospacedDigit()
                        .padding(.vertical, 4)
                        .padding(.horizontal, 6)
                        .overlay {
                            if let effectPreviewStart { SumToolsWave(start: effectPreviewStart) }
                        }
                    Spacer()
                    Button("Try Effect") {
                        let start = Date()
                        effectPreviewStart = start
                        Task { @MainActor in
                            try? await Task.sleep(for: .seconds(SumToolsWave.duration))
                            if effectPreviewStart == start { effectPreviewStart = nil }
                        }
                    }
                }
            }
        }
        .settingsFormStyle()
    }
}

private struct BehaviorSettings: View {
    @AppStorage(SumlineSettings.sidebarAtLaunchKey) private var sidebarAtLaunch = "closed"
    @AppStorage(SumlineSettings.menuBarIconKey) private var menuBarIcon = true
    @AppStorage(SumlineSettings.globalHotKeyKey) private var globalHotKey = true
    @AppStorage(SumlineSettings.errorHighlightKey) private var errorHighlight = true
    @AppStorage(SumlineSettings.errorBarKey) private var errorBar = true
    @AppStorage(SumlineSettings.animationsKey) private var animations = true

    var body: some View {
        Form {
            Section("Window") {
                Picker("Sidebar at launch", selection: $sidebarAtLaunch) {
                    Text("Closed").tag("closed")
                    Text("Open").tag("open")
                    Text("As I left it").tag("last")
                }
                Toggle("Show Sumline in the menu bar", isOn: $menuBarIcon)
                Toggle("Open Sumline with ⌃⌥N from anywhere", isOn: $globalHotKey)
            }
            Section("Errors") {
                Toggle("Tint lines that have an error", isOn: $errorHighlight)
                Toggle("Show the full error under the editor", isOn: $errorBar)
            }
            Section {
                Toggle("Animations", isOn: $animations)
            } footer: {
                Text("With Reduce Motion on in System Settings, Sumline only fades.")
            }
        }
        .settingsFormStyle()
    }
}

private extension View {
    func settingsFormStyle() -> some View {
        formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)
    }
}
