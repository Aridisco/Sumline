import AppKit
import SwiftUI

/// UserDefaults keys and defaults shared by @AppStorage readers. Defaults keep the app's original behavior.
nonisolated enum SumlineSettings {
    static let precisionKey = "precision"
    static let fontSizeKey = "fontSize"
    static let appearanceKey = "appearance"
    static let globalHotKeyKey = "globalHotKey"
    /// "standard", "scientific" or "engineering" (`NumberNotation`).
    static let notationKey = "notation"
    static let inspectorVisibleKey = "inspectorVisible"
    static let inspectorAtLaunchKey = "inspectorAtLaunch"
    static let defaultPrecision = 4
    static let defaultFontSize = 15.0
    static let emPixelsKey = "emPixels"
    static let ppiKey = "ppi"
    static let defaultEmPixels = 16.0
    static let defaultPPI = 96.0

    // AI
    static let aiEnabledKey = "aiEnabled"
    static let inlineSuggestionsKey = "inlineSuggestions"
    /// "aiAndRules" or "rules".
    static let inlineSourceKey = "inlineSource"
    static let unitRewritesKey = "unitRewrites"
    static let suggestionDelayKey = "suggestionDelay"
    static let defaultSuggestionDelay = 0.34
    /// The saved raw value of TextWaveTiming.Effect.
    static let sumToolsEffectKey = "sumToolsEffect"
    /// "short", "medium" or "slow" (`TextWaveTiming.Speed`).
    static let sumToolsSpeedKey = "sumToolsSpeed"

    // Behavior
    /// "closed", "open" or "last".
    static let sidebarAtLaunchKey = "sidebarAtLaunch"
    static let defaultPanelAtLaunch = "open"
    static let lastSidebarOpenKey = "lastSidebarOpen"
    static let menuBarIconKey = "menuBarIcon"
    /// The list of names that opens while typing (F5 still opens it by hand).
    static let completionListKey = "completionList"
    static let errorHighlightKey = "errorHighlight"
    static let sectionNumbersKey = "sectionNumbers"
    static let errorBarKey = "errorBar"
    static let animationsKey = "animations"
    /// Functions every note can use, one `f(x) = …` per line.
    static let functionLibraryKey = "functionLibrary"

    /// Read by the engine; never below 1, so a cleared field can't divide by zero.
    nonisolated static var emPixels: Double { max(1, UserDefaults.standard.object(forKey: emPixelsKey) as? Double ?? defaultEmPixels) }
    nonisolated static var ppi: Double { max(1, UserDefaults.standard.object(forKey: ppiKey) as? Double ?? defaultPPI) }

    nonisolated static var notation: NumberNotation { NumberNotation(rawValue: UserDefaults.standard.string(forKey: notationKey) ?? "") ?? .standard }

    static func inspectorStartsVisible(in defaults: UserDefaults = .standard) -> Bool {
        switch defaults.string(forKey: inspectorAtLaunchKey) {
        case "hidden": false
        case "last": defaults.object(forKey: inspectorVisibleKey) == nil || defaults.bool(forKey: inspectorVisibleKey)
        default: true
        }
    }

    /// Missing means on; `bool(forKey:)` also reads a `-completionList NO` launch argument, which `object as? Bool` would not.
    nonisolated static var isCompletionListOn: Bool {
        UserDefaults.standard.object(forKey: completionListKey) == nil || UserDefaults.standard.bool(forKey: completionListKey)
    }

    nonisolated static var functionLibrary: String { UserDefaults.standard.string(forKey: functionLibraryKey) ?? "" }

    /// Read outside SwiftUI views (the AI service); a missing value means the default, on.
    // bool(forKey:) also reads "NO" from a launch argument, which `as? Bool` treats as missing.
    nonisolated static var isAIEnabled: Bool { UserDefaults.standard.object(forKey: aiEnabledKey) == nil || UserDefaults.standard.bool(forKey: aiEnabledKey) }

    @MainActor static func apply(appearance: String) {
        NSApp.appearance = switch appearance {
        case "light": NSAppearance(named: .aqua)
        case "dark": NSAppearance(named: .darkAqua)
        default: nil
        }
        #if DEBUG
        // `-simulateIncreasedContrast YES` at launch: the high-contrast appearances, to check them without the system setting.
        if UserDefaults.standard.bool(forKey: "simulateIncreasedContrast") {
            let isDark = (NSApp.appearance ?? NSApp.effectiveAppearance).bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            NSApp.appearance = NSAppearance(named: isDark ? .accessibilityHighContrastDarkAqua : .accessibilityHighContrastAqua)
        }
        #endif
    }
}

struct SumlineSettingsView: View {
    private enum Tab: Hashable, CaseIterable { case general, ai, behavior }

    @State private var tab = Tab.general
    @State private var heights: [Tab: CGFloat] = [:]
    @State private var barHeight: CGFloat = 0
    @AppStorage(SumlineSettings.animationsKey) private var animations = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var moves: Bool { animations && !reduceMotion }

    var body: some View {
        VStack(spacing: 0) {
            SettingsTabBar(tabs: [(Tab.general, "General", "gearshape"), (.ai, "AI", "text.badge.plus"), (.behavior, "Behavior", "slider.horizontal.3")],
                           selection: $tab)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { barHeight = $0 }
            // The window follows the page height by itself (see SettingsWindowConfigurator); the pages only fade.
            ZStack(alignment: .top) {
                switch tab {
                case .general: GeneralSettings().transition(pageTransition)
                case .ai: AISettings().transition(pageTransition)
                case .behavior: BehaviorSettings().transition(pageTransition)
                }
            }
            // minHeight 0: while the window is still growing, a taller page is cut at the bottom instead of pushing the tabs.
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
            .clipped()
            .animation(moves ? SettingsMotion.page : nil, value: tab)
        }
        // A constant ideal height: SwiftUI never resizes the window by itself, the configurator does.
        .frame(width: 460)
        .frame(minHeight: 0, idealHeight: 700, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea(.container, edges: .top)
        .background(SumlineAppearance.canvas.ignoresSafeArea())
        .background(alignment: .top) { measurers }
        .background(SettingsWindowConfigurator(height: barHeight + (heights[tab] ?? 0), animated: moves))
        .toggleStyle(.sumline)
    }

    /// Invisible copies of the three pages that only report their heights.
    private var measurers: some View {
        ZStack(alignment: .top) {
            ForEach(Tab.allCases, id: \.self) { which in
                Group {
                    switch which {
                    case .general: GeneralSettings()
                    case .ai: AISettings()
                    case .behavior: BehaviorSettings()
                    }
                }
                .frame(width: 460)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[which] = $0 }
            }
        }
        .toggleStyle(.sumline)
        .opacity(0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The old page fades fast, the new one rises 6 pt and fades in just after, so the two never blur together.
    private var pageTransition: AnyTransition {
        guard moves else { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 6)).animation(SettingsMotion.enter),
            removal: .opacity.animation(SettingsMotion.exit))
    }
}

private struct SettingsPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 22) { content }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct GeneralSettings: View {
    private static let sample = "rate = 65 €/h\nbuild = 31 h * rate\nvat = 22% of build"
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @AppStorage(SumlineSettings.appearanceKey) private var appearance = "system"
    @AppStorage(SumlineSettings.emPixelsKey) private var emPixels = SumlineSettings.defaultEmPixels
    @AppStorage(SumlineSettings.ppiKey) private var ppi = SumlineSettings.defaultPPI
    @AppStorage(SumlineSettings.functionLibraryKey) private var functionLibrary = ""
    @Environment(CurrencyRateStore.self) private var rates

    /// The library read as a note: reserved names and lines that aren't definitions are flagged.
    private var libraryProblems: [String] {
        CalculatorEngine(functionLibrary: "").evaluate(document: functionLibrary).compactMap { line in
            let text = CalculatorEngine.calculableText(of: line.source)
            if let message = line.message, UserFunction.definition(in: text) != nil { return String(localized: "Line \(line.id + 1): \(message)") }
            return text.isEmpty || UserFunction.definition(in: text) != nil ? nil : String(localized: "Line \(line.id + 1) isn’t a definition like f(x) = …")
        }
    }

    var body: some View {
        SettingsPage {
            displayPreview
            SettingsSection(number: "1.1", title: "Display") {
                SettingsRow(title: "Appearance", symbol: SettingsSymbols.appearance) {
                    SumlineSegmented(label: "Appearance", options: [("system", "System"), ("light", "Light"), ("dark", "Dark")], selection: $appearance)
                }
                SettingsRow(title: "Font size", symbol: SettingsSymbols.fontSize) {
                    HStack(spacing: 10) {
                        SumlineSlider(label: "Font size", value: $fontSize, range: 10...24, step: 1)
                        Text("\(Int(fontSize)) pt")
                            .monospacedDigit()
                            .contentTransition(.numericText(value: fontSize))
                            .animation(.smooth(duration: 0.2), value: fontSize)
                            .frame(width: 44, alignment: .trailing)
                            .foregroundStyle(SumlineAppearance.inkSecondary)
                    }
                }
                SettingsRow(title: "Decimal places", symbol: SettingsSymbols.decimals) {
                    SumlineStepper(label: "Decimal places", value: $precision, range: 0...10)
                }
                SettingsRow(title: "Number notation", symbol: SettingsSymbols.notation) {
                    SumlineSegmented(label: "Number notation", options: [
                        (NumberNotation.standard.rawValue, "Standard"),
                        (NumberNotation.scientific.rawValue, "Scientific"),
                        (NumberNotation.engineering.rawValue, "Engineering"),
                    ], selection: $notation)
                }
                SettingsRow(title: "1 em in px", symbol: SettingsSymbols.em) {
                    TextField("1 em in px", value: $emPixels, format: .number)
                        .sumlineField().frame(width: 84).multilineTextAlignment(.trailing)
                }
                SettingsRow(title: "Screen density (ppi)", symbol: SettingsSymbols.density) {
                    TextField("Screen density (ppi)", value: $ppi, format: .number)
                        .sumlineField().frame(width: 84).multilineTextAlignment(.trailing)
                }
            }
            SettingsSection(number: "1.2", title: "Exchange rates") {
                HStack(spacing: 12) {
                    SettingsIcon(symbol: SettingsSymbols.rates)
                    Circle()
                        .fill(rates.ecbUpdateFailed ? SumlineAppearance.error : SumlineAppearance.mark)
                        .frame(width: 7, height: 7)
                        .accessibilityHidden(true)
                    Text(rates.isUpdatingECB ? "Updating…" : rates.current.summary)
                        .foregroundStyle(SumlineAppearance.ink)
                    Spacer()
                    Button("Update now") {
                        Task { await rates.refreshECBNow() }
                    }
                    .buttonStyle(SumlineSecondaryButtonStyle())
                    .disabled(rates.isUpdatingECB)
                }
                if rates.ecbUpdateFailed {
                    Text("Couldn’t update ECB rates.")
                        .foregroundStyle(SumlineAppearance.error)
                }
            }
            SettingsSection(number: "1.3", title: "Functions",
                            footer: "One per line, like vat(x) = x * 1.22. Every note can use them; a note’s own definition wins.") {
                HStack(alignment: .top, spacing: 12) {
                    SettingsIcon(symbol: SettingsSymbols.functions)
                    TextEditor(text: $functionLibrary)
                        .font(Font(SumlineAppearance.editorFont(size: 13) as CTFont))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .frame(height: 84)
                        .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
                        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.hairline))
                        .accessibilityLabel("Functions for every note")
                }
                ForEach(libraryProblems, id: \.self) { problem in
                    Label(problem, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(SumlineAppearance.error)
                }
            }
        }
        .onChange(of: appearance) { SumlineSettings.apply(appearance: appearance) }
    }

    private var displayPreview: some View {
        let lines = CalculatorEngine(rates: rates.current, functionLibrary: "").evaluate(document: Self.sample)
        let notation = NumberNotation(rawValue: notation) ?? .standard
        let regular = Font(SumlineAppearance.editorFont(size: fontSize) as CTFont)
        let variable = Font(SumlineAppearance.editorFont(size: fontSize, weight: SumlineAppearance.variableWeight) as CTFont)
        var scope = SyntaxScope()
        let labels = lines.map { line in
            var label = AttributedString(line.source)
            label.font = regular
            label.foregroundColor = SumlineAppearance.ink
            for span in SyntaxHighlighter.spans(in: line.source, scope: &scope) {
                guard let range = Range(span.range, in: line.source),
                      let start = AttributedString.Index(range.lowerBound, within: label),
                      let end = AttributedString.Index(range.upperBound, within: label) else { continue }
                label[start..<end].foregroundColor = Color(nsColor: SumlineAppearance.syntaxColor(for: span.role))
                if span.role == .variable { label[start..<end].font = variable }
            }
            return label
        }
        return VStack(spacing: 6) {
            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(labels[line.id])
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if let result = line.formattedResult(precision: precision, notation: notation) {
                        Text(verbatim: result)
                            .font(regular)
                            .foregroundStyle(SumlineAppearance.result)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .layoutPriority(1)
                    }
                }
            }
        }
        .padding(12)
        .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Display preview")
        .accessibilityIdentifier("displayPreview")
    }
}

private struct AISettings: View {
    @AppStorage(SumlineSettings.aiEnabledKey) private var aiEnabled = true
    @AppStorage(SumlineSettings.inlineSuggestionsKey) private var inlineSuggestions = true
    @AppStorage(SumlineSettings.inlineSourceKey) private var inlineSource = "aiAndRules"
    @AppStorage(SumlineSettings.unitRewritesKey) private var unitRewrites = true
    @AppStorage(SumlineSettings.suggestionDelayKey) private var delay = SumlineSettings.defaultSuggestionDelay
    @AppStorage(SumlineSettings.sumToolsEffectKey) private var effect = TextWaveTiming.Effect.lime.rawValue
    @AppStorage(SumlineSettings.sumToolsSpeedKey) private var speed = TextWaveTiming.Speed.medium.rawValue
    @State private var tryToken = 0

    var body: some View {
        SettingsPage {
            SettingsSection(number: "2.1", title: "Apple Intelligence",
                            footer: "When off, fixes and suggestions come only from Sumline’s own rules.") {
                SettingsToggle("Use Apple Intelligence", symbol: SettingsSymbols.intelligence, isOn: $aiEnabled)
            }
            SettingsSection(number: "2.2", title: "Suggestions") {
                SettingsToggle("Show gray suggestions (Tab to accept)", symbol: SettingsSymbols.ghost, isOn: $inlineSuggestions)
                // With Apple Intelligence off, show the source actually in use.
                SettingsRow(title: "Suggestions from", symbol: SettingsSymbols.source) {
                    SumlineSegmented(label: "Suggestions from",
                                     options: [("aiAndRules", "AI and rules"), ("rules", "Rules only")],
                                     selection: aiEnabled ? $inlineSource : .constant("rules"))
                }
                .disabled(inlineSuggestions == false || aiEnabled == false)
                SettingsToggle("Suggest fixes for odd units, like km·EUR", symbol: SettingsSymbols.oddUnits, isOn: $unitRewrites)
                    .disabled(inlineSuggestions == false)
                SettingsRow(title: "Wait before suggesting", symbol: SettingsSymbols.wait) {
                    HStack(spacing: 10) {
                        SumlineSlider(label: "Wait before suggesting", value: $delay, range: 0.1...2, step: 0.05)
                        Text("\(delay.formatted(.number.precision(.fractionLength(2)))) s")
                            .monospacedDigit()
                            .contentTransition(.numericText(value: delay))
                            .animation(.smooth(duration: 0.2), value: delay)
                            .frame(width: 48, alignment: .trailing)
                            .foregroundStyle(SumlineAppearance.inkSecondary)
                    }
                }
                .disabled(inlineSuggestions == false)
            }
            SettingsSection(number: "2.3", title: "SumTools") {
                SettingsRow(title: "Effect when applying", symbol: SettingsSymbols.effect) {
                    SumlineSegmented(label: "Effect when applying", options: [
                        (TextWaveTiming.Effect.lime.rawValue, "Lime"),
                        (TextWaveTiming.Effect.multicolor.rawValue, "Multicolor"),
                        (TextWaveTiming.Effect.off.rawValue, "Off"),
                    ], selection: $effect)
                }
                SettingsRow(title: "Speed", symbol: SettingsSymbols.speed) {
                    SumlineSegmented(label: "Speed", options: [
                        (TextWaveTiming.Speed.short.rawValue, "Short"),
                        (TextWaveTiming.Speed.medium.rawValue, "Medium"),
                        (TextWaveTiming.Speed.slow.rawValue, "Slow"),
                    ], selection: $speed)
                }
                .disabled(TextWaveTiming.Effect.saved(effect) == .off)
                HStack(alignment: .center, spacing: 12) {
                    WaveSampleView(playToken: tryToken)
                        .frame(height: 70)
                        .accessibilityHidden(true)
                    Button("Try Effect") { tryToken += 1 }
                        .buttonStyle(SumlineSecondaryButtonStyle())
                }
            }
        }
    }
}

private struct BehaviorSettings: View {
    @AppStorage(SumlineSettings.sidebarAtLaunchKey) private var sidebarAtLaunch = SumlineSettings.defaultPanelAtLaunch
    @AppStorage(SumlineSettings.inspectorAtLaunchKey) private var inspectorAtLaunch = SumlineSettings.defaultPanelAtLaunch
    @AppStorage(SumlineSettings.menuBarIconKey) private var menuBarIcon = true
    @AppStorage(SumlineSettings.globalHotKeyKey) private var globalHotKey = true
    @AppStorage(SumlineSettings.completionListKey) private var completionList = true
    @AppStorage(SumlineSettings.sectionNumbersKey) private var sectionNumbers = true
    @AppStorage(SumlineSettings.errorHighlightKey) private var errorHighlight = true
    @AppStorage(SumlineSettings.errorBarKey) private var errorBar = true
    @AppStorage(SumlineSettings.animationsKey) private var animations = true
    @Environment(NoteStore.self) private var store
    @Environment(CurrencyRateStore.self) private var rates
    @State private var copiedDiagnostics = false

    var body: some View {
        SettingsPage {
            SettingsSection(number: "3.1", title: "Launch") {
                SettingsRow(title: "Sidebar at launch", symbol: SettingsSymbols.sidebar) {
                    SumlineSegmented(label: "Sidebar at launch", options: [("closed", "Closed"), ("open", "Open"), ("last", "As I left it")],
                                     selection: $sidebarAtLaunch)
                }
                SettingsRow(title: "Inspector at launch", symbol: SettingsSymbols.inspector) {
                    SumlineSegmented(label: "Inspector at launch", options: [("open", "Open"), ("last", "As I left it"), ("hidden", "Hidden")],
                                     selection: $inspectorAtLaunch)
                }
                SettingsToggle("Show Sumline in the menu bar", symbol: SettingsSymbols.menuBar, isOn: $menuBarIcon)
                SettingsToggle("Open the mini window with ⌃⌥N", symbol: SettingsSymbols.miniWindow, isOn: $globalHotKey)
            }
            SettingsSection(number: "3.2", title: "Editor",
                            footer: "A list of variables, units and functions. Press F5 to open it yourself. While it shows, gray suggestions wait.") {
                SettingsToggle("Suggest names while typing", symbol: SettingsSymbols.names, isOn: $completionList)
                SettingsToggle("Number sections, like [1.0]", symbol: SettingsSymbols.sections, isOn: $sectionNumbers)
            }
            SettingsSection(number: "3.3", title: "Errors") {
                SettingsToggle("Tint lines that have an error", symbol: SettingsSymbols.errorTint, isOn: $errorHighlight)
                SettingsToggle("Show the full error under the editor", symbol: SettingsSymbols.errorBar, isOn: $errorBar)
            }
            SettingsSection(number: "3.4", title: "Motion", footer: "With Reduce Motion on in System Settings, Sumline only fades.") {
                SettingsToggle("Animations", symbol: SettingsSymbols.motion, isOn: $animations)
            }
            SettingsSection(number: "3.5", title: "Diagnostics",
                            footer: "Versions, Apple Intelligence, exchange rates and how many notes you have. Never what your notes say.") {
                SettingsRow(title: copiedDiagnostics ? "Copied" : "For a bug report", symbol: SettingsSymbols.diagnostics) {
                    Button("Copy Diagnostic Info", action: copyDiagnostics)
                        .buttonStyle(SumlineSecondaryButtonStyle())
                }
            }
        }
    }

    private func copyDiagnostics() {
        let info = DiagnosticInfo.current(noteCount: store.notes.count, rates: rates.current,
                                          ai: SumlineAIService().availability())
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(info.text, forType: .string)
        copiedDiagnostics = true
        AccessibilityNotification.Announcement(String(localized: "Diagnostic info copied")).post()
    }
}
