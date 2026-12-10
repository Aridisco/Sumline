import AppKit
import SwiftUI

/// Read-only sample for Settings › "Try Effect": shows the fix in preview green, then plays the real wave on it.
struct WaveSampleView: NSViewRepresentable {
    static let before = "fuel = 450 km * 0.08 EUR\nper person = 90 EUR / 3\ntotal hotel + fuel"
    static let after = "fuel = 450 km * 0.08 EUR/km\nper_person = 90 EUR / 3\ntotal = hotel + fuel"
    /// Incremented by the Try Effect button.
    var playToken: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSTextView {
        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = false
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 0, height: 4)
        textView.setAccessibilityElement(false)
        context.coordinator.textView = textView
        context.coordinator.show(Self.before, green: [])
        return textView
    }

    func updateNSView(_ textView: NSTextView, context: Context) {
        guard playToken != context.coordinator.token else { return }
        context.coordinator.token = playToken
        context.coordinator.play()
    }

    final class Coordinator {
        var token = 0
        weak var textView: NSTextView? {
            didSet { wave = textView.map { TextWaveController(textView: $0) } }
        }
        private var wave: TextWaveController?
        private var pending: Task<Void, Never>?

        func play() {
            pending?.cancel()
            wave?.finish()
            let effect = TextWaveTiming.Effect.saved(UserDefaults.standard.string(forKey: SumlineSettings.sumToolsEffectKey))
            if effect == .off {
                show(WaveSampleView.after, green: [])
                return
            }
            let changed = TextDiff.changedRanges(from: WaveSampleView.before, to: WaveSampleView.after)
            show(WaveSampleView.after, green: changed)
            // A moment in green, as in the editor's preview, then the wave as Tab plays it.
            pending = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(0.6))
                guard Task.isCancelled == false, let self else { return }
                self.show(WaveSampleView.after, green: [])
                self.wave?.play(ranges: changed)
            }
        }

        func show(_ text: String, green: [NSRange]) {
            guard let storage = textView?.textStorage else { return }
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 6
            let content = NSMutableAttributedString(string: text, attributes: [
                .font: SumlineAppearance.editorFont(size: SumlineSettings.defaultFontSize),
                .foregroundColor: SumlineAppearance.inkColor,
                .paragraphStyle: paragraph
            ])
            for range in green { content.addAttribute(.foregroundColor, value: SumlineAppearance.previewColor, range: range) }
            storage.setAttributedString(content)
        }
    }
}
