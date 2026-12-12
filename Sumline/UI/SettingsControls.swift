import SwiftUI

// The controls of the Settings window, drawn from Sumline's own tokens instead of the system's.
// Each keeps the accessibility of the control it replaces: a toggle is still a toggle, a slider still adjustable.

private extension Animation {
    static let settings = Animation.smooth(duration: 0.22 * SettingsMotion.slow)
}

/// Mono, semibold: section numbers, headers and tab names.
private func settingsMono(_ size: CGFloat, _ weight: SumlineAppearance.Weight = .semibold) -> Font {
    Font(SumlineAppearance.editorFont(size: size, weight: weight) as CTFont)
}

// MARK: Toggle

/// A lime switch with the label on its left; the whole row is the target.
/// The knob and track animate from the value itself, so they move even when the change reaches the view late (@AppStorage).
struct SumlineToggleStyle: ToggleStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 12) {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(configuration.isOn ? SumlineAppearance.mark : SumlineAppearance.inkTertiary.opacity(0.35))
                    Circle()
                        .fill(configuration.isOn ? Color(nsColor: SumlineAppearance.graphite) : SumlineAppearance.ink)
                        .frame(width: 18, height: 18)
                        .offset(x: configuration.isOn ? 18 : 2)
                }
                .frame(width: 38, height: 22)
                .animation(reduceMotion ? nil : .spring(duration: 0.32 * SettingsMotion.slow, bounce: 0.3), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.4)
        .animation(.smooth(duration: 0.22), value: isEnabled)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

extension ToggleStyle where Self == SumlineToggleStyle {
    static var sumline: SumlineToggleStyle { SumlineToggleStyle() }
}

// MARK: Segmented

struct SumlineSegmented<Value: Hashable>: View {
    let label: LocalizedStringKey
    let options: [(value: Value, title: LocalizedStringKey)]
    @Binding var selection: Value
    @Namespace private var highlight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index]
                let selected = option.value == selection
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .font(.callout)
                        .foregroundStyle(selected ? SumlineAppearance.ink : SumlineAppearance.inkSecondary)
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium - 2)
                                    .fill(SumlineAppearance.selection.opacity(0.16))
                                    .matchedGeometryEffect(id: "segment", in: highlight)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : .settings, value: selection)
        .fixedSize()
        .padding(2)
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.hairline))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(label))
    }
}

// MARK: Stepper

struct SumlineStepper: View {
    let label: LocalizedStringKey
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 0) {
            stepButton("minus", delta: -1)
            Text("\(value)")
                .font(settingsMono(13, .regular))
                .monospacedDigit()
                .frame(width: 40)
                .contentTransition(.numericText(value: Double(value)))
                .animation(.settings, value: value)
            stepButton("plus", delta: 1)
        }
        .padding(2)
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue("\(value)")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + 1, range.upperBound)
            case .decrement: value = max(value - 1, range.lowerBound)
            @unknown default: break
            }
        }
    }

    private func stepButton(_ symbol: String, delta: Int) -> some View {
        let next = value + delta
        return Button {
            value = next
        } label: {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SumlineAppearance.ink)
                .frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!range.contains(next))
        .opacity(range.contains(next) ? 1 : 0.35)
    }
}

// MARK: Slider

/// A lime bar with a round knob. Drags and arrow keys snap to `step`.
struct SumlineSlider: View {
    let label: LocalizedStringKey
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var width: CGFloat = 160
    @Environment(\.isEnabled) private var isEnabled

    private var fraction: Double { (value - range.lowerBound) / (range.upperBound - range.lowerBound) }

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(SumlineAppearance.hairline).frame(height: 4)
            Capsule().fill(SumlineAppearance.mark).frame(width: max(0, width * fraction), height: 4)
            Circle()
                .fill(SumlineAppearance.ink)
                .overlay(Circle().stroke(SumlineAppearance.hairline))
                .frame(width: 16, height: 16)
                .offset(x: width * fraction - 8)
        }
        .frame(width: width, height: 24)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
            let raw = range.lowerBound + Double(min(max(drag.location.x / width, 0), 1)) * (range.upperBound - range.lowerBound)
            let snapped = (raw / step).rounded() * step
            value = min(max(snapped, range.lowerBound), range.upperBound)
        })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue("\(value.formatted(.number.precision(.fractionLength(0...2))))")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + step, range.upperBound)
            case .decrement: value = max(value - step, range.lowerBound)
            @unknown default: break
            }
        }
    }
}

// MARK: Field

extension View {
    /// A plain text field with a hairline outline on the sidebar ground.
    func sumlineField() -> some View {
        textFieldStyle(.plain)
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.hairline))
    }
}

// MARK: Sections and rows

/// `[1.1] Display` over a hairline, then rows separated by hairlines. A footer sits under the last row.
struct SettingsSection<Content: View>: View {
    let number: String
    let title: LocalizedStringKey
    var footer: LocalizedStringKey?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(verbatim: "[\(number)]").foregroundStyle(SumlineAppearance.accent)
                Text(title)
                Rectangle().fill(SumlineAppearance.hairline).frame(height: 1)
                    .accessibilityHidden(true)
            }
            .font(settingsMono(12))
            .foregroundStyle(SumlineAppearance.ink)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .padding(.bottom, 4)
            Group(subviews: content) { rows in
                ForEach(rows.indices, id: \.self) { index in
                    rows[index]
                        .padding(.vertical, 11)
                    if index < rows.count - 1 {
                        Rectangle().fill(SumlineAppearance.hairline.opacity(0.6)).frame(height: 1)
                            .accessibilityHidden(true)
                    }
                }
            }
            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
        }
    }
}

enum SettingsSymbols {
    static let appearance = "circle.lefthalf.filled", fontSize = "textformat.size", decimals = "textformat.123"
    static let notation = "x.squareroot", em = "ruler", density = "display", rates = "arrow.triangle.2.circlepath"
    static let functions = "function", intelligence = "cpu", ghost = "text.cursor", source = "arrow.triangle.branch"
    static let oddUnits = "exclamationmark.triangle", wait = "timer", effect = "wand.and.stars"
    static let speed = "gauge.with.dots.needle.67percent", sidebar = "sidebar.left", inspector = "sidebar.right"
    static let menuBar = "menubar.rectangle", miniWindow = "macwindow", names = "list.bullet", sections = "list.number"
    static let errorTint = "paintbrush.pointed", errorBar = "rectangle.bottomthird.inset.filled", motion = "waveform.path"

    static let all = [appearance, fontSize, decimals, notation, em, density, rates, functions, intelligence, ghost, source,
                      oddUnits, wait, effect, speed, sidebar, inspector, menuBar, miniWindow, names, sections,
                      errorTint, errorBar, motion]
}

/// The symbol at the left of a setting: it says what the row is about before it is read.
struct SettingsIcon: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 17))
            .foregroundStyle(SumlineAppearance.inkSecondary)
            .frame(width: 28, height: 28)
            .accessibilityHidden(true)
    }
}

/// A switch row with its icon.
struct SettingsToggle: View {
    let title: LocalizedStringKey
    let symbol: String
    @Binding var isOn: Bool

    init(_ title: LocalizedStringKey, symbol: String, isOn: Binding<Bool>) {
        self.title = title
        self.symbol = symbol
        _isOn = isOn
    }

    var body: some View {
        HStack(spacing: 12) {
            SettingsIcon(symbol: symbol)
            Toggle(title, isOn: $isOn)
        }
    }
}

/// A label on the left, its control on the right. Disabled rows fade instead of snapping to grey.
struct SettingsRow<Control: View>: View {
    let title: LocalizedStringKey
    let symbol: String
    var detail: LocalizedStringKey?
    @ViewBuilder let control: Control
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            SettingsIcon(symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).lineLimit(2)
                if let detail {
                    Text(detail).font(.caption).foregroundStyle(SumlineAppearance.inkSecondary)
                }
            }
            Spacer(minLength: 8)
            control
        }
        .foregroundStyle(SumlineAppearance.ink)
        .opacity(isEnabled ? 1 : 0.4)
        .animation(.settings, value: isEnabled)
    }
}

// MARK: Tabs

struct SettingsTabBar<Tab: Hashable>: View {
    let tabs: [(value: Tab, title: LocalizedStringKey, symbol: String)]
    @Binding var selection: Tab
    @Namespace private var underline
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 28) {
            ForEach(tabs.indices, id: \.self) { index in
                let tab = tabs[index]
                let selected = tab.value == selection
                Button {
                    withAnimation(reduceMotion ? nil : .settings) { selection = tab.value }
                } label: {
                    VStack(spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: tab.symbol).accessibilityHidden(true)
                            // The semibold width is always reserved, so the neighbours don't shift when a tab is selected.
                            Text(tab.title).font(settingsMono(13, .semibold)).hidden()
                                .overlay(alignment: .leading) { Text(tab.title) }
                        }
                        .font(settingsMono(13, selected ? .semibold : .regular))
                        .foregroundStyle(selected ? SumlineAppearance.ink : SumlineAppearance.inkSecondary)
                        ZStack {
                            Color.clear.frame(width: 24, height: 2)
                            if selected {
                                Capsule().fill(SumlineAppearance.mark).frame(width: 24, height: 2)
                                    .matchedGeometryEffect(id: "underline", in: underline)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
        }
        .padding(.horizontal, 24)
        .padding(.top, 44) // below the traffic lights: the title bar is transparent
        .overlay(alignment: .bottom) {
            Rectangle().fill(SumlineAppearance.hairline).frame(height: 1).accessibilityHidden(true)
        }
    }
}

/// Timings of the tab switch. In debug builds SUMLINE_SLOWMO=15 plays it 15 times slower to inspect single frames.
enum SettingsMotion {
    static let slow: Double = {
        #if DEBUG
        return Double(ProcessInfo.processInfo.environment["SUMLINE_SLOWMO"] ?? "") ?? 1
        #else
        return 1
        #endif
    }()
    static let window = 0.34 * slow
    static let page = Animation.smooth(duration: 0.3 * slow)
    static let enter = Animation.smooth(duration: 0.28 * slow).delay(0.1 * slow)
    static let exit = Animation.easeOut(duration: 0.12 * slow)
}

// MARK: Window

/// Hides the title bar and owns the window height. SwiftUI would resize the window by itself, in a step that doesn't
/// match the page, so the hosting view stops driving the size and the window is animated here, top edge fixed.
struct SettingsWindowConfigurator: NSViewRepresentable {
    /// The height the window should have, title bar included.
    var height: CGFloat
    var animated: Bool

    func makeNSView(context: Context) -> Probe { Probe() }

    func updateNSView(_ view: Probe, context: Context) {
        view.apply(height: height, animated: animated)
    }

    final class Probe: NSView {
        private var observers: [NSObjectProtocol] = []
        private var watching: [NSKeyValueObservation] = []
        private var watched = Set<ObjectIdentifier>()
        private var target: CGFloat = 0
        private var wanted: (height: CGFloat, animated: Bool)?

        override func viewDidMoveToWindow() {
            guard let window else { return }
            configure(window)
            if let wanted { apply(height: wanted.height, animated: false) }
            DispatchQueue.main.async { self.configure(window) }
            // AppKit puts the title bar material back whenever the window changes state, so the look is enforced
            // on every window event, a few times after opening, and by watching the view itself.
            let names: [Notification.Name] = [NSWindow.didUpdateNotification, NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification,
                                              NSWindow.didResizeNotification, NSWindow.didChangeOcclusionStateNotification]
            observers = names.map { name in
                NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in self?.enforce(window) }
            }
            for delay in [0.05, 0.2, 0.5, 1.0] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.enforce(window) }
            }
        }

        func apply(height: CGFloat, animated: Bool) {
            wanted = (height, animated)
            guard let window, height > 0, abs(height - target) > 0.5 else { return }
            let first = target == 0
            target = height
            let height = height.rounded()
            let top = window.frame.maxY
            let frame = NSRect(x: window.frame.minX, y: top - height, width: window.frame.width, height: height)
            if first || !animated || !window.isVisible {
                window.setFrame(frame, display: true)
            } else {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = SettingsMotion.window
                    context.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0.0, 0.1, 1.0)
                    window.animator().setFrame(frame, display: true)
                }
            }
        }

        /// Cheap check on every update; does the work only when AppKit has undone something.
        private func enforce(_ window: NSWindow) {
            if window.titlebarAppearsTransparent == false || window.titleVisibility != .hidden || window.backgroundColor != SumlineAppearance.canvasColor {
                configure(window)
            } else if let frame = window.contentView?.superview {
                hideMaterials(in: frame, except: window.contentView)
            }
        }

        private func configure(_ window: NSWindow) {
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.titlebarSeparatorStyle = .none
            window.styleMask.insert(.fullSizeContentView)
            window.isMovableByWindowBackground = true
            window.isOpaque = true
            window.backgroundColor = SumlineAppearance.canvasColor
            window.standardWindowButton(.zoomButton)?.isEnabled = false
            // The title bar still paints its own material on top of the window color; hide it, keeping the buttons.
            if let frame = window.contentView?.superview { hideMaterials(in: frame, except: window.contentView) }
        }

        /// Hides the view again the moment AppKit shows it.
        private func watch(_ view: NSView) {
            guard watched.insert(ObjectIdentifier(view)).inserted else { return }
            watching.append(view.observe(\.isHidden, options: [.new]) { view, _ in if !view.isHidden { view.isHidden = true } })
            watching.append(view.observe(\.alphaValue, options: [.new]) { view, _ in if view.alphaValue != 0 { view.alphaValue = 0 } })
        }

        private func hideMaterials(in view: NSView, except content: NSView?) {
            for sub in view.subviews where sub !== content {
                let name = String(describing: type(of: sub))
                if sub is NSVisualEffectView || name.contains("TitlebarDecoration") || name.contains("TitlebarBackground") {
                    if !sub.isHidden { sub.isHidden = true }
                    if sub.alphaValue != 0 { sub.alphaValue = 0 }
                    watch(sub)
                }
                hideMaterials(in: sub, except: content)
            }
        }

        deinit { observers.forEach(NotificationCenter.default.removeObserver) }
    }
}
