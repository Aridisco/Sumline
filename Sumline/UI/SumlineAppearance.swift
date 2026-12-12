import AppKit
import CoreText
import SwiftUI

/// The "Colonna" identity in three levels: brand colors, interface roles, and the syntax of what the user types.
/// Every text role keeps WCAG AA (≥4.5:1) on both `canvas` and `sidebar`, and ≥7:1 with Increased Contrast;
/// `ghostColor` stays between 3:1 and 4.5:1 on purpose, since a suggestion is not part of the note yet.
/// `AppearanceTests` measures these pairs.
enum SumlineAppearance {
    // MARK: 1 · Brand

    /// The signal color: totals, the active line and focus on dark grounds.
    static let lime = rgb(0xC3EC2F)
    /// The logo's dash and small marks on light grounds. Never text: it is 2.06:1 on white.
    static let limeLight = rgb(0x9EC200)
    /// Ink on light grounds and the app icon.
    static let graphite = rgb(0x1B1E1B)
    /// The editor ground in dark mode.
    static let night = rgb(0x0F100E)

    /// Receipt paper (template gallery, note receipt): always light, so it is drawn in the light roles.
    static let paperTone = Tone(light: 0xF3F3F1, dark: 0xF3F3F1)
    static let paperColor = color(paperTone)
    static let paper = Color(nsColor: paperColor)
    static let paperField = Color(nsColor: color(Tone(light: 0xFFFFFF, dark: 0xFFFFFF)))

    // MARK: 2 · Interface roles

    static let canvasTone = Tone(light: 0xFFFFFF, dark: 0x0F100E, contrastDark: 0x000000)
    static let canvasColor = color(canvasTone)
    /// Sidebar, inspector, active line.
    static let sidebarTone = Tone(light: 0xFAFBF8, dark: 0x1B1C1A, contrastLight: 0xF3F3F1)
    static let sidebarColor = color(sidebarTone)
    static let inkTone = Tone(light: 0x1B1E1B, dark: 0xF3F3F1, contrastLight: 0x000000, contrastDark: 0xFFFFFF)
    static let inkColor = color(inkTone)
    static let inkSecondaryTone = Tone(light: 0x555653, dark: 0xA1A2A0, contrastLight: 0x3D3E3B, contrastDark: 0xC2C6C2)
    static let inkSecondaryColor = color(inkSecondaryTone)
    /// Comments and the quietest labels.
    static let inkTertiaryTone = Tone(light: 0x6B6C69, dark: 0x8A8B88, contrastLight: 0x45463F, contrastDark: 0xB0B2AE)
    static let inkTertiaryColor = color(inkTertiaryTone)
    static let hairlineTone = Tone(light: 0xE6E6E4, dark: 0x2B2C29, contrastLight: 0x8A8B88, contrastDark: 0xA1A2A0)
    static let hairlineColor = color(hairlineTone)
    /// Lime as text or icon: the full lime on dark, a dark lime on light (6.6:1), where the full lime would vanish.
    static let accentTone = Tone(light: 0x556004, dark: 0xC3EC2F, contrastLight: 0x3F4700)
    static let accentColor = color(accentTone)
    /// The caret: graphite on light, lime on dark.
    static let cursorTone = Tone(light: 0x1B1E1B, dark: 0xC3EC2F, contrastLight: 0x000000)
    static let cursorColor = color(cursorTone)
    /// The small dash that marks the active line and totals.
    static let markTone = Tone(light: 0x9EC200, dark: 0xC3EC2F)
    static let markColor = color(markTone)
    /// Selection fill; use it with low opacity (about 14%).
    static let selectionColor = lime
    /// The editor's native text selection, using the reference colors in dark mode.
    static let editorSelectionFillTone = Tone(light: 0xEAF2CD, dark: 0x252B14, contrastLight: 0xDCE9AE, contrastDark: 0x344219)
    static let editorSelectionInkTone = Tone(light: 0x4A5404, dark: 0xDEFA9E, contrastLight: 0x314000, contrastDark: 0xF0FFBA)
    static let editorSelectionFillColor = color(editorSelectionFillTone)
    static let editorSelectionInkColor = color(editorSelectionInkTone)
    static let inspectedVariableFillColor = selectionColor.withAlphaComponent(0.16)
    /// Highlight (⇧⌘H): the lime chip of sheet R02, as on the variable the inspector shows, with the text's own colours.
    static let manualHighlightColor = color(Tone(light: 0x9EC200, dark: 0xC3EC2F), darkAlpha: 0.12, lightAlpha: 0.2)
    static let manualHighlightOutlineColor = color(Tone(light: 0x9EC200, dark: 0xC3EC2F), darkAlpha: 0.45, lightAlpha: 0.7)
    /// Results stay in ink; only totals take the accent.
    static let resultColor = inkColor
    static let errorTone = Tone(light: 0xB3261E, dark: 0xFF8A80, contrastLight: 0x8C1D18, contrastDark: 0xFFB4AB)
    static let errorColor = color(errorTone)
    /// Stale exchange rates and other soft warnings.
    static let warningTone = Tone(light: 0x8A5A00, dark: 0xF2C14E, contrastLight: 0x6B4500, contrastDark: 0xF7D27A)
    static let warningColor = color(warningTone)

    static let canvas = Color(nsColor: canvasColor)
    static let sidebar = Color(nsColor: sidebarColor)
    static let ink = Color(nsColor: inkColor)
    static let inkSecondary = Color(nsColor: inkSecondaryColor)
    static let inkTertiary = Color(nsColor: inkTertiaryColor)
    static let hairline = Color(nsColor: hairlineColor)
    static let accent = Color(nsColor: accentColor)
    static let mark = Color(nsColor: markColor)
    static let selection = Color(nsColor: selectionColor)

    // Notes sidebar rows (sheet R12): on dark a lime wash with a lime outline; on light a solid graphite row.
    static let rowSelectedFillColor = color(Tone(light: 0x1B1E1B, dark: 0xC3EC2F), darkAlpha: 0.12)
    static let rowSelectedOutlineColor = color(Tone(light: 0x1B1E1B, dark: 0xC3EC2F), darkAlpha: 0.45)
    static let rowSelectedInkColor = color(Tone(light: 0xF3F3F1, dark: 0xF3F3F1))
    static let rowSelectedInkSecondaryColor = color(Tone(light: 0xA1A2A0, dark: 0xA1A2A0))
    static let rowSelectedTotalColor = color(Tone(light: 0xC3EC2F, dark: 0xDDFA9E))
    static let rowHoverColor = color(Tone(light: 0x1B1E1B, dark: 0xFFFFFF), darkAlpha: 0.05, lightAlpha: 0.05)
    static let rowSelectedFill = Color(nsColor: rowSelectedFillColor)
    static let rowSelectedOutline = Color(nsColor: rowSelectedOutlineColor)
    static let rowSelectedInk = Color(nsColor: rowSelectedInkColor)
    static let rowSelectedInkSecondary = Color(nsColor: rowSelectedInkSecondaryColor)
    static let rowSelectedTotal = Color(nsColor: rowSelectedTotalColor)
    static let rowHover = Color(nsColor: rowHoverColor)
    // Context menus (sheets R14, R15): the row under the pointer is lime with graphite text on dark,
    // graphite with light text on light; destructive rows fill with the error colour.
    static let menuHighlight = Color(nsColor: color(Tone(light: 0x1B1E1B, dark: 0xC3EC2F)))
    static let menuHighlightInk = Color(nsColor: color(Tone(light: 0xF3F3F1, dark: 0x1B1E1B)))
    static let menuDestructiveInk = Color(nsColor: color(Tone(light: 0xFFFFFF, dark: 0x1B1E1B)))
    static let result = Color(nsColor: resultColor)
    static let error = Color(nsColor: errorColor)
    static let warning = Color(nsColor: warningColor)
    static let preview = Color(nsColor: previewColor)

    /// The colors a note or folder can take in the sidebar, in the order the picker shows them.
    /// Names are stored in `notes.json`, so existing ones never change; every tone holds AA as text on both grounds.
    static let sidebarTints: [(name: String, tone: Tone)] = [
        ("lime", accentTone),
        ("green", Tone(light: 0x2E7D32, dark: 0x8FD694, contrastLight: 0x225C25)),
        ("teal", unitTone),
        ("sky", Tone(light: 0x0E6E8C, dark: 0x7DD3EC, contrastLight: 0x0B5870)),
        ("blue", Tone(light: 0x2B5EA8, dark: 0x8DB8F2, contrastLight: 0x255190)),
        ("indigo", Tone(light: 0x3A4FA0, dark: 0xA9B1F2, contrastLight: 0x384C9A)),
        ("violet", functionTone),
        ("magenta", Tone(light: 0x9C2E9C, dark: 0xE6A0E6, contrastLight: 0x862886)),
        ("pink", Tone(light: 0xB03A78, dark: 0xF2A0C8, contrastLight: 0x8D2E60)),
        ("rose", errorTone),
        ("orange", Tone(light: 0xB4510A, dark: 0xF5A56B, contrastLight: 0x853C07)),
        ("amber", warningTone),
        ("sand", Tone(light: 0x7D6A3F, dark: 0xD9C79A, contrastLight: 0x5C4E2F)),
        ("brown", Tone(light: 0x7A5238, dark: 0xD1AB8E, contrastLight: 0x6E4A32)),
        ("slate", Tone(light: 0x4A5B6B, dark: 0xA9BCCB, contrastLight: 0x445462)),
    ]

    static func sidebarItemTint(_ name: String?) -> Color {
        guard let tone = sidebarTints.first(where: { $0.name == name })?.tone else { return inkSecondary }
        return Color(nsColor: color(tone))
    }

    // MARK: 3 · Syntax

    static let unitTone = Tone(light: 0x22625C, dark: 0x7FC8C0, contrastLight: 0x174A45, contrastDark: 0xA6E0D9)
    private static let unitColor = color(unitTone)
    /// Variables differ by weight (`variableWeight`) as well as hue, so they never rely on color alone.
    static let variableTone = Tone(light: 0x4A5404, dark: 0xDDFA9E, contrastLight: 0x3A4200, contrastDark: 0xE7F5B0)
    private static let variableColor = color(variableTone)
    static let functionTone = Tone(light: 0x5546B0, dark: 0xB9B2F0, contrastLight: 0x3F3290, contrastDark: 0xD4CFF7)
    private static let functionColor = color(functionTone)
    /// SumTools text that is shown but not applied yet.
    static let previewColor = accentColor
    /// The bright middle of the "Lime" wave, between the preview color and the ink.
    static let waveFlashTone = Tone(light: 0x9EC200, dark: 0xF0FFBA)
    static let waveFlashColor = color(waveFlashTone)

    /// The "Multicolor" wave's middle color for a letter at `phase` (0…1): hues in 24 steps, so letters share tints.
    static func waveHue(phase: Double) -> NSColor {
        let hue = (0.92 + 0.35 * (phase * 24).rounded() / 24).truncatingRemainder(dividingBy: 1)
        return NSColor(hue: hue, saturation: 0.5, brightness: 0.88, alpha: 1)
    }
    /// Gray suggestion after the caret (3.3:1 light, 3.2:1 dark; 4.8:1 and 5.0:1 with Increased Contrast).
    static let ghostTone = Tone(light: 0x8A8B88, dark: 0x6A6B68, contrastLight: 0x6B6C69, contrastDark: 0x8A8B88)
    static let ghostColor = color(ghostTone)

    #if !SUMLINE_WIDGET
    static func syntaxColor(for role: SyntaxRole) -> NSColor {
        switch role {
        case .number: inkColor
        case .unit: unitColor
        case .variable: variableColor
        case .function: functionColor
        case .label, .operator: inkSecondaryColor
        case .comment: inkTertiaryColor
        }
    }
    #endif

    // MARK: Shape

    /// Corner radii: a small fixed set, from the boards. A rounded element inset in a rounded one keeps their corners
    /// concentric, outer = inner + the padding between them, so nested elements sit 4 pt in (8 in 12, 4 in 8).
    /// The rule holds where the padding is smaller than the outer radius; past that the corners are not concentric.
    enum Radius {
        /// Key caps, receipt paper, the smallest chips.
        static let small: CGFloat = 4
        /// Buttons, fields, rows, tiles.
        static let medium: CGFloat = 8
        /// Panels and popups that hold medium elements 4 pt in.
        static let large: CGFloat = 12
    }

    // MARK: Type

    static let emptySearchIconFont = Font.title2
    static let emptySearchTitleFont = Font.headline
    static let emptySearchDetailFont = Font.callout

    /// Spline Sans Mono weights used by the editor (the font is variable, 300–700).
    enum Weight: CGFloat {
        case regular = 400, medium = 500, semibold = 600

        fileprivate var system: NSFont.Weight {
            switch self {
            case .regular: .regular
            case .medium: .medium
            case .semibold: .semibold
            }
        }
    }

    static let variableWeight = Weight.medium

    /// Editor, results and inspector values: Spline Sans Mono, bundled under the OFL (`Fonts/SplineSansMono-OFL.txt`).
    /// Falls back to the system monospaced font if the bundled file cannot be registered.
    static func editorFont(size: CGFloat, weight: Weight = .regular) -> NSFont {
        guard isEditorFontAvailable, let regular = NSFont(name: editorFontName, size: size) else {
            return .monospacedSystemFont(ofSize: size, weight: weight.system)
        }
        guard weight != .regular else { return regular }
        let variation = NSFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let descriptor = regular.fontDescriptor.addingAttributes([variation: [weightAxis: weight.rawValue]])
        return NSFont(descriptor: descriptor, size: size) ?? regular
    }

    /// The note's title (a `#` first line): 26 pt at the default 15 pt text.
    static func titleFont(size: CGFloat) -> NSFont {
        editorFont(size: size * 26 / 15, weight: .semibold)
    }

    /// Section headings (`#` lines after the title): the editor size, semibold, after a lime `[n.0]`.
    static func sectionFont(size: CGFloat) -> NSFont {
        editorFont(size: size, weight: .semibold)
    }

    /// The editor's rhythm: every line is 32 pt tall at the default 15 pt text, and scales with it.
    static func editorLineHeight(for size: CGFloat) -> CGFloat { (size * 32 / 15).rounded() }

    /// Space added under each line so that `editorLineHeight` holds.
    static func editorLineSpacing(for size: CGFloat) -> CGFloat {
        max(4, editorLineHeight(for: size) - naturalLineHeight(of: editorFont(size: size)))
    }

    /// Under the title: room for its caption line and the gap before the first section.
    static func titleSpacing(for size: CGFloat) -> CGFloat { (size * 44 / 15).rounded() }

    static func naturalLineHeight(of font: NSFont) -> CGFloat {
        NSLayoutManager().defaultLineHeight(for: font)
    }

    static let editorFontName = "SplineSansMono-Regular"
    /// The OpenType `wght` axis tag.
    private static let weightAxis = 0x7767_6874

    static let isEditorFontAvailable: Bool = {
        if NSFont(name: editorFontName, size: 12) != nil { return true }
        guard let url = Bundle.main.url(forResource: "SplineSansMono", withExtension: "ttf")
            ?? Bundle.main.url(forResource: "SplineSansMono", withExtension: "ttf", subdirectory: "Fonts") else { return false }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        return NSFont(name: editorFontName, size: 12) != nil
    }()

    // MARK: Helpers

    private static func rgb(_ value: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(value >> 16 & 0xFF) / 255, green: CGFloat(value >> 8 & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }

    /// One color in the four modes: light, dark, and each with Increased Contrast (falls back to the plain value).
    struct Tone: Sendable {
        let light: Int
        let dark: Int
        var contrastLight: Int?
        var contrastDark: Int?

        init(light: Int, dark: Int, contrastLight: Int? = nil, contrastDark: Int? = nil) {
            self.light = light
            self.dark = dark
            self.contrastLight = contrastLight
            self.contrastDark = contrastDark
        }

        func value(dark isDark: Bool, contrast: Bool) -> Int {
            isDark ? (contrast ? contrastDark : nil) ?? dark : (contrast ? contrastLight : nil) ?? light
        }
    }

    private static let highContrastNames: Set<NSAppearance.Name> = [
        .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua,
        .accessibilityHighContrastVibrantLight, .accessibilityHighContrastVibrantDark,
    ]

    /// `-simulateIncreasedContrast YES` (DEBUG): the appearance handed to the color provider keeps the plain aqua name.
    #if DEBUG
    private static let simulatesIncreasedContrast = UserDefaults.standard.bool(forKey: "simulateIncreasedContrast")
    #else
    private static let simulatesIncreasedContrast = false
    #endif

    private static func color(_ tone: Tone, darkAlpha: CGFloat = 1, lightAlpha: CGFloat = 1) -> NSColor {
        NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            // `bestMatch` folds the high-contrast appearances into aqua/darkAqua, so read the name and the setting.
            let isContrast = highContrastNames.contains(appearance.name)
                || NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
                || simulatesIncreasedContrast
            return rgb(tone.value(dark: isDark, contrast: isContrast)).withAlphaComponent(isDark ? darkAlpha : lightAlpha)
        }
    }
}
