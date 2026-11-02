import AppKit
import SwiftUI

enum SumlineAppearance {
    static let canvasColor = dynamic(light: NSColor(red: 0.975, green: 0.975, blue: 0.97, alpha: 1),
                                     dark: NSColor(red: 0.105, green: 0.115, blue: 0.14, alpha: 1))
    static let resultColor = dynamic(light: NSColor(red: 0.16, green: 0.48, blue: 0.04, alpha: 1),
                                     dark: NSColor(red: 0.55, green: 0.87, blue: 0.18, alpha: 1))
    static let canvas = Color(nsColor: canvasColor)
    static let result = Color(nsColor: resultColor)

    private static func dynamic(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
    }
}
