import AppKit
import QuartzCore

/// When each letter's wave starts: a diagonal from the top-left letter to the bottom-right one.
nonisolated enum TextWaveTiming {
    enum Effect: String {
        case lime = "terracotta"
        case multicolor
        case off

        static func saved(_ value: String?) -> Self {
            value.flatMap(Self.init(rawValue:)) ?? .lime
        }
    }

    enum Speed: String, CaseIterable {
        case short, medium, slow

        /// Time from the first letter's start to the last one's, before shortening for few letters.
        var sweep: Double { switch self { case .short: 0.30; case .medium: 0.55; case .slow: 0.90 } }
        /// How long each letter animates.
        var letter: Double { switch self { case .short: 0.30; case .medium: 0.45; case .slow: 0.70 } }
    }

    /// 0 for the first letter the wave reaches, 1 for the last. `centers` are in flipped coordinates (y down).
    static func phases(of centers: [CGPoint]) -> [Double] {
        guard let first = centers.first else { return [] }
        var minX = first.x, maxX = first.x, minY = first.y, maxY = first.y
        for point in centers {
            minX = min(minX, point.x); maxX = max(maxX, point.x)
            minY = min(minY, point.y); maxY = max(maxY, point.y)
        }
        let raw = centers.map { point in
            let nx = maxX > minX ? (point.x - minX) / (maxX - minX) : 0
            let ny = maxY > minY ? (point.y - minY) / (maxY - minY) : 0
            return Double(0.7 * nx + 0.3 * ny)
        }
        let low = raw.min() ?? 0, high = raw.max() ?? 0
        return raw.map { high > low ? ($0 - low) / (high - low) : 0 }
    }

    /// A short change (`/km`) gets a shorter sweep, so its few letters don't wait on each other.
    static func sweep(_ speed: Speed, letters: Int) -> Double {
        speed.sweep * min(1, Double(max(letters - 1, 0)) / 12)
    }
}

/// SumTools' wave over a text view's changed letters. Each letter is lifted off the text as a layer masked to its
/// glyph, recolored from the preview green to the text color and briefly enlarged, then handed back to the real text.
final class TextWaveController {
    private weak var textView: NSTextView?
    private var overlay: WaveOverlayView?
    private var container: CALayer?
    private var startTime: CFTimeInterval = 0
    private var finishWork: DispatchWorkItem?
    private var widthObserver: NSObjectProtocol?

    init(textView: NSTextView) { self.textView = textView }

    /// Starts the wave on `ranges` (UTF-16, in the text as it is now), using the SumTools settings.
    /// Does nothing with Animations off; with Reduce Motion the letters only fade, all together.
    func play(ranges: [NSRange]) {
        finish()
        let defaults = UserDefaults.standard
        let effect = TextWaveTiming.Effect.saved(defaults.string(forKey: SumlineSettings.sumToolsEffectKey))
        guard effect != .off,
              defaults.object(forKey: SumlineSettings.animationsKey) == nil || defaults.bool(forKey: SumlineSettings.animationsKey),
              let textView, let layoutManager = textView.layoutManager, let textContainer = textView.textContainer,
              let storage = textView.textStorage, let window = textView.window else { return }
        var reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        #if DEBUG
        if defaults.bool(forKey: "waveReduceMotion") { reduceMotion = true } // `-waveReduceMotion YES`, to check it without the system setting
        #endif
        let speed = TextWaveTiming.Speed(rawValue: defaults.string(forKey: SumlineSettings.sumToolsSpeedKey) ?? "") ?? .medium
        let multicolor = effect == .multicolor
        let scale = window.backingScaleFactor
        layoutManager.ensureLayout(for: textContainer)

        let letters = lettersToAnimate(in: ranges, textView: textView, layoutManager: layoutManager, textContainer: textContainer,
                                       storage: storage, scale: scale)
        guard letters.isEmpty == false else { return }
        let phases = TextWaveTiming.phases(of: letters.map { CGPoint(x: $0.glyphBox.midX, y: $0.glyphBox.midY) })
        let sweep = reduceMotion ? 0 : TextWaveTiming.sweep(speed, letters: letters.count)

        let resolve: (NSColor) -> CGColor = { color in
            var resolved = color.cgColor
            textView.effectiveAppearance.performAsCurrentDrawingAppearance { resolved = color.cgColor }
            return resolved
        }
        let green = resolve(SumlineAppearance.previewColor)
        let flash = resolve(SumlineAppearance.waveFlashColor)

        let overlay = WaveOverlayView(frame: textView.bounds)
        overlay.autoresizingMask = [.width, .height]
        let container = CALayer()
        container.frame = overlay.bounds
        // Layer geometry is y-up unless flipped; letter frames are in the text view's y-down coordinates.
        container.isGeometryFlipped = overlay.layer?.contentsAreFlipped() == false
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        overlay.layer?.addSublayer(container)
        textView.addSubview(overlay)
        let now = container.convertTime(CACurrentMediaTime(), from: nil)
        // Each letter cross-fades between copies of its glyph already in each color: plain images are cheap for the
        // compositor, where a masked layer per letter cost ~80 ms a frame with 1,000 letters.
        var tinted: [TintKey: CGImage] = [:]
        let tint = { (mask: CGImage, color: CGColor) -> CGImage in
            let key = TintKey(mask: ObjectIdentifier(mask), color: color.components ?? [])
            if let image = tinted[key] { return image }
            let image = Self.tinted(mask, color) ?? mask
            tinted[key] = image
            return image
        }
        for (letter, phase) in zip(letters, phases) {
            let ink = resolve(letter.ink)
            let layer = CALayer()
            layer.frame = letter.frame
            layer.contentsScale = scale
            layer.contents = tint(letter.mask, ink)

            let begin = now + phase * sweep
            let color = CAKeyframeAnimation(keyPath: "contents")
            if reduceMotion {
                color.values = [green, ink].map { tint(letter.mask, $0) }
            } else if multicolor {
                color.values = [green, resolve(SumlineAppearance.waveHue(phase: phase)), ink].map { tint(letter.mask, $0) }
                color.keyTimes = [0, 0.4, 1]
            } else {
                color.values = [green, flash, ink].map { tint(letter.mask, $0) }
                color.keyTimes = [0, 0.35, 1]
            }
            color.beginTime = begin
            color.duration = speed.letter
            color.fillMode = .backwards // green and still until its wave arrives
            layer.add(color, forKey: "color")
            if reduceMotion == false {
                let grow = CAKeyframeAnimation(keyPath: "transform.scale")
                grow.values = [1, 1.12, 1]
                grow.keyTimes = [0, 0.3, 1]
                grow.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut)]
                grow.beginTime = begin
                grow.duration = speed.letter
                layer.add(grow, forKey: "grow")
            }
            container.addSublayer(layer)
            layoutManager.addTemporaryAttribute(.foregroundColor, value: NSColor.clear, forCharacterRange: letter.range)
        }
        CATransaction.commit()
        self.overlay = overlay
        self.container = container
        startTime = now

        // A new width reflows the text, so the letters would no longer sit on it.
        let width = textView.frame.width
        textView.postsFrameChangedNotifications = true
        widthObserver = NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: textView, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                if (note.object as? NSView)?.frame.width != width { self?.finish() }
            }
        }
        let work = DispatchWorkItem { [weak self] in self?.finish() }
        finishWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + sweep + speed.letter, execute: work)
        #if DEBUG
        // `-waveFreezeAt 0.5` at launch holds every wave at that fraction, to check single frames on screen.
        if let fraction = defaults.string(forKey: "waveFreezeAt").flatMap(Double.init) { freeze(at: fraction * (sweep + speed.letter)) }
        #endif
    }

    /// Holds the running wave `seconds` after its start, until `finish()`.
    func freeze(at seconds: Double) {
        guard let container else { return }
        finishWork?.cancel()
        container.speed = 0
        container.timeOffset = startTime + seconds
    }

    /// Ends the wave at once and shows the real text again. Safe to call any time, also after the text changed.
    func finish() {
        finishWork?.cancel()
        finishWork = nil
        if let widthObserver { NotificationCenter.default.removeObserver(widthObserver) }
        widthObserver = nil
        guard let overlay else { return }
        self.overlay = nil
        container = nil
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let textView, let layoutManager = textView.layoutManager {
            // The whole text: after an edit the hidden ranges may have moved.
            layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: NSRange(location: 0, length: (textView.string as NSString).length))
        }
        overlay.removeFromSuperview()
        CATransaction.commit()
    }

    private struct Letter {
        var range: NSRange
        /// Pixel-aligned, padded rect the mask covers, in text view coordinates.
        var frame: CGRect
        /// The glyph's typographic box (ascender to descender): its center is the scale's fixed point.
        var glyphBox: CGRect
        var mask: CGImage
        var ink: NSColor
    }

    private struct TintKey: Hashable {
        var mask: ObjectIdentifier
        var color: [CGFloat]
    }

    /// The glyph's shape filled with `color`.
    private static func tinted(_ mask: CGImage, _ color: CGColor) -> CGImage? {
        guard let context = CGContext(data: nil, width: mask.width, height: mask.height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        let rect = CGRect(x: 0, y: 0, width: mask.width, height: mask.height)
        context.draw(mask, in: rect)
        context.setBlendMode(.sourceIn)
        context.setFillColor(color)
        context.fill(rect)
        return context.makeImage()
    }

    private struct MaskKey: Hashable {
        var text: String
        var font: NSFont
        var phaseX: Int, phaseY: Int
        var width: Int, height: Int
    }

    /// Visible, on-screen letters of `ranges`. Off-screen ones keep the real text, already in its final color.
    private func lettersToAnimate(in ranges: [NSRange], textView: NSTextView, layoutManager: NSLayoutManager,
                                  textContainer: NSTextContainer, storage: NSTextStorage, scale: CGFloat) -> [Letter] {
        let text = storage.string as NSString
        let origin = textView.textContainerOrigin
        let visible = textView.visibleRect
        var masks: [MaskKey: CGImage] = [:]
        var letters: [Letter] = []
        for range in ranges where NSMaxRange(range) <= text.length {
            var location = range.location
            while location < NSMaxRange(range) {
                let composed = text.rangeOfComposedCharacterSequence(at: location)
                var characters = NSRange()
                let glyphs = layoutManager.glyphRange(forCharacterRange: composed, actualCharacterRange: &characters)
                // A ligature covers more than one character: it is one letter.
                location = max(NSMaxRange(composed), NSMaxRange(characters))
                guard glyphs.length > 0, text.substring(with: characters).contains(where: { $0.isWhitespace == false }),
                      let font = storage.attribute(.font, at: characters.location, effectiveRange: nil) as? NSFont else { continue }
                let firstGlyph = glyphs.location
                let fragment = layoutManager.lineFragmentRect(forGlyphAt: firstGlyph, effectiveRange: nil)
                let advance = layoutManager.boundingRect(forGlyphRange: glyphs, in: textContainer)
                let baseline = origin.y + fragment.minY + layoutManager.location(forGlyphAt: firstGlyph).y
                let glyphBox = CGRect(x: origin.x + advance.minX, y: baseline - font.ascender,
                                      width: advance.width, height: font.ascender - font.descender)
                guard glyphBox.intersects(visible) else { continue }
                let pad = ceil(font.pointSize * 0.2)
                // Aligned to the window's pixels, not the view's: the text view may sit at a fractional position.
                let frame = textView.backingAlignedRect(glyphBox.insetBy(dx: -pad, dy: -pad), options: .alignAllEdgesOutward)
                let phaseX = Int((((glyphBox.minX - frame.minX) * scale).truncatingRemainder(dividingBy: 1) * 16).rounded())
                let phaseY = Int((((baseline - frame.minY) * scale).truncatingRemainder(dividingBy: 1) * 16).rounded())
                let key = MaskKey(text: text.substring(with: characters), font: font, phaseX: phaseX, phaseY: phaseY,
                                  width: Int((frame.width * scale).rounded()), height: Int((frame.height * scale).rounded()))
                var drawn = masks[key]
                // Font smoothing depends on the glyph color, so it is drawn in the text view's own appearance.
                if drawn == nil {
                    textView.effectiveAppearance.performAsCurrentDrawingAppearance {
                        drawn = self.drawMask(glyphs: glyphs, frame: frame, scale: scale, layoutManager: layoutManager, origin: origin)
                    }
                }
                guard let mask = drawn else { continue }
                masks[key] = mask
                let ink = storage.attribute(.foregroundColor, at: characters.location, effectiveRange: nil) as? NSColor ?? SumlineAppearance.inkColor
                letters.append(Letter(range: characters, frame: frame, glyphBox: glyphBox, mask: mask, ink: ink))
            }
        }
        return letters
    }

    /// The glyph drawn by the layout manager itself at its laid-out position, so its shape matches the real text.
    /// Only the alpha matters: it is filled with each color the letter goes through.
    private func drawMask(glyphs: NSRange, frame: CGRect, scale: CGFloat, layoutManager: NSLayoutManager, origin: CGPoint) -> CGImage? {
        let width = Int((frame.width * scale).rounded()), height = Int((frame.height * scale).rounded())
        guard width > 0, height > 0,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        // The text view draws with font smoothing (slightly heavier stems); the mask must match it.
        context.setAllowsFontSmoothing(true)
        context.setShouldSmoothFonts(true)
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -frame.minX, y: -frame.minY)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        layoutManager.drawGlyphs(forGlyphRange: glyphs, at: origin)
        NSGraphicsContext.restoreGraphicsState()
        return context.makeImage()
    }
}

/// Holds the wave's letters inside the text view, so they scroll with it. Invisible to clicks and VoiceOver.
private final class WaveOverlayView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { nil }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func isAccessibilityElement() -> Bool { false }
}
