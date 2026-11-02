import AppKit
import SwiftUI

struct WindowAppearanceConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowAppearanceView {
        WindowAppearanceView()
    }

    func updateNSView(_ nsView: WindowAppearanceView, context: Context) {}
}

final class WindowAppearanceView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()

        guard let window else { return }
        window.backgroundColor = SumlineAppearance.canvasColor
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isOpaque = true
    }
}
