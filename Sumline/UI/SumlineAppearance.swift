import AppKit
import SwiftUI

/// Warm ivory/clay palette; text colours keep WCAG AA (≥4.5:1) on `canvas` and `sidebar` in both modes.
enum SumlineAppearance {
    static let canvasColor = dynamic(light: 0xFAF9F5, dark: 0x1F1E1D)
    static let sidebarColor = dynamic(light: 0xF0EEE6, dark: 0x262624)
    static let inkColor = dynamic(light: 0x141413, dark: 0xFAF9F5)
    static let inkSecondaryColor = dynamic(light: 0x6B6A64, dark: 0xB0AEA5)
    static let hairlineColor = dynamic(light: 0xE8E6DC, dark: 0x3A3936)
    static let accentColor = dynamic(light: 0xC15F3C, dark: 0xD97757)
    // The brand clay #D97757 is only 2.96:1 on ivory, so light-mode results use a darker clay.
    static let resultColor = dynamic(light: 0xA9502F, dark: 0xE08A6D)
    static let errorColor = dynamic(light: 0xB53B2E, dark: 0xE5786B)
    /// SumTools text that is shown but not applied yet (5.1:1 / 7.0:1).
    static let previewColor = dynamic(light: 0x5E7046, dark: 0x9BAF7E)

    static let canvas = Color(nsColor: canvasColor)
    static let sidebar = Color(nsColor: sidebarColor)
    static let ink = Color(nsColor: inkColor)
    static let inkSecondary = Color(nsColor: inkSecondaryColor)
    static let hairline = Color(nsColor: hairlineColor)
    static let accent = Color(nsColor: accentColor)
    static let result = Color(nsColor: resultColor)
    static let error = Color(nsColor: errorColor)
    static let preview = Color(nsColor: previewColor)

    /// Editor text: SF Pro with fixed-width digits, so numbers line up without a terminal look.
    static func editorFont(size: CGFloat) -> NSFont {
        .monospacedDigitSystemFont(ofSize: size, weight: .regular)
    }

    /// `#` heading lines in the editor, in the system serif (New York).
    static func headingFont(size: CGFloat) -> NSFont {
        let base = NSFont.systemFont(ofSize: size * 1.3, weight: .semibold)
        return base.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: 0) } ?? base
    }

    // Editor token colors, all at least 4.5:1 on the canvas and the sidebar (7:1 with Increased Contrast).
    // They are the warm palette's companions: sky, cactus, fig and kraft, each toned down to sit next to the clay results.
    private static let numberColor = dynamic(light: 0x426C96, dark: 0x7FAAD6, contrastLight: 0x2E4F72, contrastDark: 0xB0CCEA)
    private static let unitColor = dynamic(light: 0x3F7261, dark: 0x8DBFAA, contrastLight: 0x245043, contrastDark: 0xB3D9C9)
    private static let variableColor = dynamic(light: 0x9B4D70, dark: 0xD58DAB, contrastLight: 0x74304F, contrastDark: 0xEBBCD0)
    private static let functionColor = dynamic(light: 0x8A5F2B, dark: 0xD4A27F, contrastLight: 0x633F14, contrastDark: 0xE6C3A8)
    private static let mutedColor = dynamic(light: 0x6B6A64, dark: 0xB0AEA5, contrastLight: 0x45443F, contrastDark: 0xD0CEC4)

    static func syntaxColor(for role: SyntaxRole) -> NSColor {
        switch role {
        case .number: numberColor
        case .unit: unitColor
        case .variable: variableColor
        case .function: functionColor
        case .label, .comment: mutedColor
        }
    }

    private static func dynamic(light: Int, dark: Int, contrastLight: Int? = nil, contrastDark: Int? = nil) -> NSColor {
        NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua])
            let isDark = match == .darkAqua || match == .accessibilityHighContrastDarkAqua
            let isContrast = match == .accessibilityHighContrastAqua || match == .accessibilityHighContrastDarkAqua
            let rgb = isDark ? (isContrast ? contrastDark : nil) ?? dark : (isContrast ? contrastLight : nil) ?? light
            return NSColor(srgbRed: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255,
                           blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
        }
    }
}
