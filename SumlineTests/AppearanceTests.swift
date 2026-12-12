import AppKit
import Testing
@testable import Sumline

/// The four modes: (dark, increased contrast, minimum ratio for text).
/// Increased Contrast cannot be switched on from a test, so the tones are measured directly.
struct AppearanceTests {
    private typealias Mode = (dark: Bool, contrast: Bool, minimum: Double)
    private static let modes: [Mode] = [(false, false, 4.5), (true, false, 4.5), (false, true, 7), (true, true, 7)]

    private static let textTones: [(String, SumlineAppearance.Tone)] = [
        ("ink", SumlineAppearance.inkTone),
        ("secondary", SumlineAppearance.inkSecondaryTone),
        ("tertiary", SumlineAppearance.inkTertiaryTone),
        ("accent", SumlineAppearance.accentTone),
        ("error", SumlineAppearance.errorTone),
        ("warning", SumlineAppearance.warningTone),
        ("unit", SumlineAppearance.unitTone),
        ("variable", SumlineAppearance.variableTone),
        ("function", SumlineAppearance.functionTone),
    ]

    @Test("Text roles meet WCAG on the canvas and the sidebar, in every mode")
    func textContrast() {
        for mode in Self.modes {
            for ground in [SumlineAppearance.canvasTone, SumlineAppearance.sidebarTone] {
                for (role, tone) in Self.textTones {
                    let ratio = contrast(tone, ground, mode)
                    #expect(ratio >= mode.minimum, "\(role) is \(ratio):1 (dark \(mode.dark), contrast \(mode.contrast))")
                }
            }
        }
    }

    @Test("All fifteen sidebar colors meet WCAG on the canvas and the sidebar, in every mode")
    func sidebarTintContrast() {
        #expect(SumlineAppearance.sidebarTints.count == 15)
        #expect(Set(SumlineAppearance.sidebarTints.map(\.name)).count == 15)
        for mode in Self.modes {
            for ground in [SumlineAppearance.canvasTone, SumlineAppearance.sidebarTone] {
                for (name, tone) in SumlineAppearance.sidebarTints {
                    let ratio = contrast(tone, ground, mode)
                    #expect(ratio >= mode.minimum, "\(name) is \(ratio):1 (dark \(mode.dark), contrast \(mode.contrast))")
                }
            }
        }
    }

    @Test("Every picker symbol exists and the picker offers no duplicates")
    func pickerSymbolsExist() {
        let all = SidebarSymbols.all
        #expect(Set(all).count == all.count)
        for symbol in all {
            #expect(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil, "\(symbol) is not an SF Symbol")
        }
    }

    @Test("Every symbol used in Settings exists")
    func settingsSymbolsExist() {
        #expect(Set(SettingsSymbols.all).count == SettingsSymbols.all.count)
        for symbol in SettingsSymbols.all {
            #expect(NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil, "\(symbol) is not an SF Symbol")
        }
    }

    @Test("An emoji icon is read from typed text and survives encoding; older files without it still load")
    func emojiIconRoundTrips() throws {
        #expect(SidebarSymbols.firstEmoji(in: "ab✈️🎉") == "✈️")
        #expect(SidebarSymbols.firstEmoji(in: "abc 123") == nil)
        let appearance = SidebarItemAppearance(symbol: nil, emoji: "🎯", color: "blue")
        let data = try JSONEncoder().encode(appearance)
        #expect(try JSONDecoder().decode(SidebarItemAppearance.self, from: data) == appearance)
        let old = Data(#"{"symbol":"star","color":"lime"}"#.utf8)
        #expect(try JSONDecoder().decode(SidebarItemAppearance.self, from: old) == SidebarItemAppearance(symbol: "star", color: "lime"))
    }

    @Test("Light text roles stay readable on receipt paper")
    func paperContrast() {
        for (role, tone) in Self.textTones {
            let ratio = contrast(tone, SumlineAppearance.paperTone, (dark: false, contrast: false, minimum: 4.5))
            #expect(ratio >= 4.5, "\(role) is \(ratio):1 on paper")
        }
    }

    @Test("Selected editor text stays readable in every appearance")
    func selectedTextContrast() {
        for mode in Self.modes {
            #expect(contrast(SumlineAppearance.editorSelectionInkTone, SumlineAppearance.editorSelectionFillTone, mode) >= mode.minimum)
        }
    }

    @Test("Suggested text stays readable but quieter than comments")
    func ghostContrast() {
        for mode in Self.modes {
            let ghost = contrast(SumlineAppearance.ghostTone, SumlineAppearance.canvasTone, mode)
            #expect(ghost >= 3)
            #expect(ghost < contrast(SumlineAppearance.inkTertiaryTone, SumlineAppearance.canvasTone, mode))
        }
    }

    @Test("The editor uses the bundled Spline Sans Mono, with real weights")
    func editorFont() {
        #expect(SumlineAppearance.isEditorFontAvailable)
        let regular = SumlineAppearance.editorFont(size: 15)
        #expect(regular.familyName == "Spline Sans Mono")
        #expect(regular.isFixedPitch)
        #expect(SumlineAppearance.editorFont(size: 15, weight: .medium).fontName.hasSuffix("-Medium"))
        #expect(SumlineAppearance.sectionFont(size: 15).fontName.hasSuffix("-SemiBold"))
    }

    private func contrast(_ a: SumlineAppearance.Tone, _ b: SumlineAppearance.Tone, _ mode: Mode) -> Double {
        let la = luminance(a.value(dark: mode.dark, contrast: mode.contrast))
        let lb = luminance(b.value(dark: mode.dark, contrast: mode.contrast))
        return ((max(la, lb) + 0.05) / (min(la, lb) + 0.05) * 100).rounded(.down) / 100
    }

    private func luminance(_ rgb: Int) -> Double {
        let channel = { (shift: Int) -> Double in
            let v = Double(rgb >> shift & 0xFF) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
    }
}
