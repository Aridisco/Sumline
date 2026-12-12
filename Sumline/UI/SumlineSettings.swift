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
        Form {
            Section { displayPreview }
            Section("Display") {
                Picker("Appearance", selection: $appearance) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
                Stepper("Font size: \(Int(fontSize)) pt", value: $fontSize, in: 10...24)
                Stepper("Decimal places: \(precision)", value: $precision, in: 0...10)
                Picker("Number notation", selection: $notation) {
                    Text("Standard").tag(NumberNotation.standard.rawValue)
                    Text("Scientific").tag(NumberNotation.scientific.rawValue)
                    Text("Engineering").tag(NumberNotation.engineering.rawValue)
                }
                TextField("1 em in px", value: $emPixels, format: .number)
                TextField("Screen density (ppi)", value: $ppi, format: .number)
            }
            Section("Exchange rates") {
                HStack {
                    if rates.isUpdatingECB {
                        Text("Updating…")
                    } else {
                        Text(rates.current.summary)
                    }
                    Spacer()
                    Button("Update now") {
                        Task { await rates.refreshECBNow() }
                    }
                    .disabled(rates.isUpdatingECB)
                }
                if rates.ecbUpdateFailed {
                    Text("Couldn’t update ECB rates.")
                        .foregroundStyle(SumlineAppearance.error)
                }
            }
            Section {
                TextEditor(text: $functionLibrary)
                    .font(.body.monospaced())
                    .frame(height: 72)
                    .accessibilityLabel("Functions for every note")
                ForEach(libraryProblems, id: \.self) { problem in
                    Label(problem, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(SumlineAppearance.error)
                }
            } header: {
                Text("Functions")
            } footer: {
                Text("One per line, like vat(x) = x * 1.22. Every note can use them; a note’s own definition wins.")
                    // Both levels: the grouped Form shows footers at the secondary level of the style.
                    .foregroundStyle(SumlineAppearance.inkSecondary, SumlineAppearance.inkSecondary)
            }
        }
        .settingsFormStyle()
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
        Form {
            Section {
                Toggle("Use Apple Intelligence", isOn: $aiEnabled)
            } header: {
                Text("Apple Intelligence")
            } footer: {
                Text("When off, fixes and suggestions come only from Sumline’s own rules.")
                    .foregroundStyle(SumlineAppearance.inkSecondary, SumlineAppearance.inkSecondary)
            }
            Section("Suggestions") {
                Toggle("Show gray suggestions (Tab to accept)", isOn: $inlineSuggestions)
                // With Apple Intelligence off, show the source actually in use.
                Picker("Suggestions from", selection: aiEnabled ? $inlineSource : .constant("rules")) {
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
                            .foregroundStyle(SumlineAppearance.inkSecondary, SumlineAppearance.inkSecondary)
                    }
                }
                .disabled(inlineSuggestions == false)
            }
            Section("SumTools") {
                Picker("Effect when applying", selection: $effect) {
                    Text("Lime").tag(TextWaveTiming.Effect.lime.rawValue)
                    Text("Multicolor").tag(TextWaveTiming.Effect.multicolor.rawValue)
                    Text("Off").tag(TextWaveTiming.Effect.off.rawValue)
                }
                .pickerStyle(.segmented)
                Picker("Speed", selection: $speed) {
                    Text("Short").tag(TextWaveTiming.Speed.short.rawValue)
                    Text("Medium").tag(TextWaveTiming.Speed.medium.rawValue)
                    Text("Slow").tag(TextWaveTiming.Speed.slow.rawValue)
                }
                .disabled(TextWaveTiming.Effect.saved(effect) == .off)
                HStack(alignment: .top) {
                    WaveSampleView(playToken: tryToken)
                        .frame(height: 70)
                        .accessibilityHidden(true)
                    Button("Try Effect") { tryToken += 1 }
                }
            }
        }
        .settingsFormStyle()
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

    var body: some View {
        Form {
            Section("Launch") {
                Picker("Sidebar at launch", selection: $sidebarAtLaunch) {
                    Text("Closed").tag("closed")
                    Text("Open").tag("open")
                    Text("As I left it").tag("last")
                }
                .pickerStyle(.segmented)
                Picker("Inspector at launch", selection: $inspectorAtLaunch) {
                    Text("Open").tag("open")
                    Text("As I left it").tag("last")
                    Text("Hidden").tag("hidden")
                }
                .pickerStyle(.segmented)
                Toggle("Show Sumline in the menu bar", isOn: $menuBarIcon)
                Toggle("Open the mini window with ⌃⌥N", isOn: $globalHotKey)
            }
            Section {
                Toggle("Suggest names while typing", isOn: $completionList)
                Toggle("Number sections, like [1.0]", isOn: $sectionNumbers)
            } header: {
                Text("Editor")
            } footer: {
                Text("A list of variables, units and functions. Press F5 to open it yourself. While it shows, gray suggestions wait.")
                    .foregroundStyle(SumlineAppearance.inkSecondary, SumlineAppearance.inkSecondary)
            }
            Section("Errors") {
                Toggle("Tint lines that have an error", isOn: $errorHighlight)
                Toggle("Show the full error under the editor", isOn: $errorBar)
            }
            Section {
                Toggle("Animations", isOn: $animations)
            } header: {
                Text("Motion")
            } footer: {
                Text("With Reduce Motion on in System Settings, Sumline only fades.")
                    .foregroundStyle(SumlineAppearance.inkSecondary, SumlineAppearance.inkSecondary)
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
