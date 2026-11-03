import AppKit
import SwiftUI

/// UserDefaults keys and defaults shared by @AppStorage readers.
enum SumlineSettings {
    static let precisionKey = "precision"
    static let fontSizeKey = "fontSize"
    static let appearanceKey = "appearance"
    static let globalHotKeyKey = "globalHotKey"
    static let defaultPrecision = 4
    static let defaultFontSize = 13.0

    static func apply(appearance: String) {
        NSApp.appearance = switch appearance {
        case "light": NSAppearance(named: .aqua)
        case "dark": NSAppearance(named: .darkAqua)
        default: nil
        }
    }
}

struct SumlineSettingsView: View {
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @AppStorage(SumlineSettings.appearanceKey) private var appearance = "system"
    @AppStorage(SumlineSettings.globalHotKeyKey) private var globalHotKey = true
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
            Toggle("Open Sumline with ⌃⌥N from anywhere", isOn: $globalHotKey)
            LabeledContent("Exchange rates", value: rates.current.summary)
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 420)
        .fixedSize(horizontal: false, vertical: true)
        .onChange(of: appearance) { SumlineSettings.apply(appearance: appearance) }
    }
}
