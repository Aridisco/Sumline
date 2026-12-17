import AppKit
import SwiftUI

/// One row of a Sumline context menu (sheets R13–R16): the system menu can't take Sumline's surface, so these are drawn here.
struct SumlineMenuItem: Identifiable {
    let id = UUID()
    var title: String = ""
    var icon: String? = nil
    var key: String? = nil
    var destructive = false
    var disabled = false
    var checked = false
    var tint: Color? = nil
    var isSeparator = false
    var children: [SumlineMenuItem] = []
    var action: (() -> Void)? = nil

    static var separator: SumlineMenuItem { SumlineMenuItem(isSeparator: true) }

    static func button(_ title: String, icon: String? = nil, key: String? = nil, destructive: Bool = false,
                       disabled: Bool = false, checked: Bool = false, tint: Color? = nil, action: @escaping () -> Void) -> SumlineMenuItem {
        SumlineMenuItem(title: title, icon: icon, key: key, destructive: destructive, disabled: disabled, checked: checked, tint: tint, action: action)
    }

    static func submenu(_ title: String, icon: String? = nil, disabled: Bool = false, _ children: [SumlineMenuItem]) -> SumlineMenuItem {
        SumlineMenuItem(title: title, icon: icon, disabled: disabled, children: children)
    }
}

extension View {
    /// Opens a Sumline menu where the view is right-clicked (or Control-clicked).
    func sumlineContextMenu(_ items: @escaping () -> [SumlineMenuItem]) -> some View {
        background(RightClickCatcher(items: items))
    }
}

/// Sees right-clicks over its view through a local event monitor, so left clicks and drags keep reaching SwiftUI.
private struct RightClickCatcher: NSViewRepresentable {
    let items: () -> [SumlineMenuItem]

    func makeNSView(context: Context) -> CatcherView { CatcherView() }
    func updateNSView(_ view: CatcherView, context: Context) { view.items = items }

    final class CatcherView: NSView {
        var items: () -> [SumlineMenuItem] = { [] }
        private var monitor: Any?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
            guard window != nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown]) { [weak self] event in
                guard let self, let window = self.window, event.window === window else { return event }
                if event.type == .leftMouseDown, event.modifierFlags.contains(.control) == false { return event }
                let point = self.convert(event.locationInWindow, from: nil)
                guard self.bounds.contains(point) else { return event }
                let items = self.items()
                guard items.isEmpty == false else { return event }
                SumlineMenuPanel.show(items, at: window.convertPoint(toScreen: event.locationInWindow), over: window)
                return nil
            }
        }

        deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
    }
}

/// A borderless panel at the pointer that hosts the menu and closes when it loses focus or a row is chosen.
final class SumlineMenuPanel: NSPanel {
    private static var current: SumlineMenuPanel?

    override var canBecomeKey: Bool { true }

    static func show(_ items: [SumlineMenuItem], at point: NSPoint, over parent: NSWindow) {
        current?.close()
        let panel = SumlineMenuPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .popUpMenu
        panel.appearance = parent.effectiveAppearance
        let size = SumlineMenuView.size(of: items)
        let host = MenuHostingView(rootView: SumlineMenuView(items: items, close: { [weak panel] in panel?.close() }))
        host.sizingOptions = []
        panel.contentView = host
        // The size is known before the panel is shown, so nothing resizes the window during its own layout.
        // The panel stays on the screen: past the bottom edge it opens upwards, past the right edge it moves left.
        var frame = NSRect(x: point.x - SumlineMenuView.margin, y: point.y - size.height + SumlineMenuView.margin,
                           width: size.width, height: size.height)
        if let screen = (parent.screen ?? NSScreen.main)?.visibleFrame {
            if frame.minY < screen.minY { frame.origin.y = min(point.y - SumlineMenuView.margin, screen.maxY - size.height) }
            frame.origin.y = max(frame.origin.y, screen.minY)
            frame.origin.x = max(screen.minX, min(frame.origin.x, screen.maxX - size.width))
        }
        panel.setFrame(frame, display: false)
        parent.addChildWindow(panel, ordered: .above)
        panel.makeKeyAndOrderFront(nil)
        current = panel
    }

    override func resignKey() {
        super.resignKey()
        close()
    }

    override func close() {
        parent?.removeChildWindow(self)
        super.close()
        if Self.current === self { Self.current = nil }
    }
}

/// Hosts the menu without the screen's safe areas: they change as the panel nears a screen edge and would ask for
/// another layout pass every time.
private final class MenuHostingView<Content: View>: NSHostingView<Content> {
    override var safeAreaInsets: NSEdgeInsets { NSEdgeInsetsZero }
}

/// The menu and, beside the row under the pointer, its submenu.
private struct SumlineMenuView: View {
    let items: [SumlineMenuItem]
    let close: () -> Void

    @State private var hovered: UUID?
    @State private var openSub: UUID?
    @State private var subHovered: UUID?
    @State private var shown = false
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let margin: CGFloat = 18

    /// Wide enough for the longest title, its icon and its key: never narrower than the sheets' 220 / 190.
    private static func width(of list: [SumlineMenuItem], minimum: CGFloat) -> CGFloat {
        let font = NSFont.systemFont(ofSize: 13)
        let widest = list.map { item -> CGFloat in
            let title = (item.title as NSString).size(withAttributes: [.font: font]).width
            let key = item.key.map { CGFloat($0.count) * 10 + 24 } ?? (item.children.isEmpty ? 0 : 18)
            return title + key
        }.max() ?? 0
        return max(minimum, (widest + 5 * 2 + 8 + 16 + 9 + 12 + 9).rounded(.up))
    }

    private var mainWidth: CGFloat { Self.width(of: items, minimum: 220) }
    private var subWidth: CGFloat { Self.width(of: items.flatMap(\.children), minimum: 190) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            panel(items, width: mainWidth, hovered: $hovered, isSub: false)
            if let openSub, let parent = items.first(where: { $0.id == openSub }) {
                panel(parent.children, width: subWidth, hovered: $subHovered, isSub: true)
                    .offset(x: mainWidth - 4, y: Self.subTop(of: parent, in: items))
                    .transition(.opacity)
            }
        }
        // Room for the submenu beside the rows: an offset view doesn't count in the size the panel is given.
        .frame(width: items.contains { $0.children.isEmpty == false } ? mainWidth - 4 + subWidth : mainWidth, alignment: .topLeading)
        .padding(.bottom, submenuOverhang)
        .padding(Self.margin)
        .fixedSize()
        .scaleEffect(shown || reduceMotion ? 1 : 0.97, anchor: .topLeading)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.12)) { shown = true }
            focused = true
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.escape) { close(); return .handled }
        .onKeyPress(.downArrow) { move(1); return .handled }
        .onKeyPress(.upArrow) { move(-1); return .handled }
        .onKeyPress(.rightArrow) {
            // Into the submenu, on its first row that can be chosen.
            if let hovered, let parent = items.first(where: { $0.id == hovered }), parent.children.isEmpty == false {
                openSub = hovered
                subHovered = parent.children.first { $0.isSeparator == false && $0.disabled == false }?.id
            }
            return .handled
        }
        .onKeyPress(.leftArrow) { openSub = nil; subHovered = nil; return .handled }
        .onKeyPress(.return) {
            let list = openSub != nil && subHovered != nil ? (items.first { $0.id == openSub }?.children ?? []) : items
            if let id = openSub != nil ? subHovered : hovered, let item = list.first(where: { $0.id == id }) { choose(item) }
            return .handled
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityIdentifier("sumlineMenu")
    }

    /// Where a row starts, from the rows above it (28 pt each, 9 pt for a separator, 5 pt of padding).
    /// Calculated, not measured: writing measured frames into state during layout made the panel lay itself out forever.
    static func top(of id: UUID, in list: [SumlineMenuItem]) -> CGFloat {
        var y: CGFloat = 0
        for item in list {
            if item.id == id { return y }
            y += item.isSeparator ? 9 : 28
        }
        return y
    }

    /// A list's height: its rows, its separators and the 5 pt of padding above and below.
    private static func height(of list: [SumlineMenuItem]) -> CGFloat {
        list.reduce(CGFloat(10)) { $0 + ($1.isSeparator ? 9 : 28) }
    }

    /// A long submenu (Services can list dozens of entries) stops at this height and scrolls.
    static let submenuMaxHeight: CGFloat = 340

    private static func subHeight(of item: SumlineMenuItem) -> CGFloat {
        min(height(of: item.children), submenuMaxHeight)
    }

    /// Where a submenu starts: beside its row, or higher when it would reach past the bottom of the main list.
    static func subTop(of item: SumlineMenuItem, in items: [SumlineMenuItem]) -> CGFloat {
        min(top(of: item.id, in: items), max(0, height(of: items) - subHeight(of: item)))
    }

    /// The panel's whole size, known before it is shown.
    static func size(of items: [SumlineMenuItem]) -> CGSize {
        let height = height(of: items)
        let main = width(of: items, minimum: 220)
        let hasSub = items.contains { $0.children.isEmpty == false }
        let sub = width(of: items.flatMap(\.children), minimum: 190)
        let overhang = items.map { item -> CGFloat in
            guard item.children.isEmpty == false else { return 0 }
            return max(0, subTop(of: item, in: items) + subHeight(of: item) - height)
        }.max() ?? 0
        return CGSize(width: (hasSub ? main - 4 + sub : main) + margin * 2, height: height + overhang + margin * 2)
    }

    /// How far the tallest submenu can reach below the last row, at most.
    private var submenuOverhang: CGFloat {
        Self.size(of: items).height - Self.margin * 2 - Self.height(of: items)
    }

    private func panel(_ list: [SumlineMenuItem], width: CGFloat, hovered: Binding<UUID?>, isSub: Bool) -> some View {
        let rows = VStack(alignment: .leading, spacing: 0) {
            ForEach(list) { item in
                if item.isSeparator {
                    Rectangle().fill(SumlineAppearance.hairline).frame(height: 1).padding(.vertical, 4).padding(.horizontal, 8)
                        .accessibilityHidden(true)
                } else {
                    row(item, on: hovered.wrappedValue == item.id || (isSub == false && openSub == item.id))
                        .id(item.id)
                        .onHover { inside in
                            guard inside, item.disabled == false else { return }
                            hovered.wrappedValue = item.id
                            if isSub == false { openSub = item.children.isEmpty ? nil : item.id; subHovered = nil }
                        }
                        .onTapGesture { choose(item) }
                }
            }
        }
        .padding(5)
        let scrolls = isSub && Self.height(of: list) > Self.submenuMaxHeight
        return Group {
            if scrolls {
                ScrollViewReader { proxy in
                    ScrollView { rows }
                        .scrollIndicators(.hidden)
                        .onChange(of: subHovered) { if let subHovered { proxy.scrollTo(subHovered) } }
                }
                .frame(height: Self.submenuMaxHeight)
            } else {
                rows
            }
        }
        .frame(width: width)
        .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large))
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large).strokeBorder(SumlineAppearance.hairline))
        .shadow(color: .black.opacity(0.35), radius: 16, y: 10)
        .accessibilityElement(children: .contain)
    }

    private func row(_ item: SumlineMenuItem, on: Bool) -> some View {
        let base: Color = item.destructive ? SumlineAppearance.error : SumlineAppearance.ink
        let ink: Color = on ? (item.destructive ? SumlineAppearance.menuDestructiveInk : SumlineAppearance.menuHighlightInk) : base
        let iconInk: Color = on ? ink : (item.destructive ? SumlineAppearance.error : SumlineAppearance.inkSecondary)
        let fill: Color = on ? (item.destructive ? SumlineAppearance.error : SumlineAppearance.menuHighlight) : .clear
        return HStack(spacing: 9) {
            ZStack {
                if let tint = item.tint {
                    RoundedRectangle(cornerRadius: 3).fill(tint).frame(width: 9, height: 9)
                } else if let icon = item.icon {
                    Image(icon).resizable().frame(width: 16, height: 16).foregroundStyle(iconInk)
                } else if item.checked {
                    Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(on ? ink : SumlineAppearance.accent)
                }
            }
            .frame(width: 16, height: 16)
            .accessibilityHidden(true)
            Text(item.title).font(.system(size: 13)).foregroundStyle(ink).lineLimit(1)
            Spacer(minLength: 12)
            if item.children.isEmpty == false {
                Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(on ? ink : SumlineAppearance.inkSecondary)
            } else if item.checked, item.icon != nil || item.tint != nil {
                Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)).foregroundStyle(on ? ink : SumlineAppearance.accent)
            } else if let key = item.key {
                Text(key).font(Font(SumlineAppearance.editorFont(size: 11) as CTFont)).foregroundStyle(on ? ink : SumlineAppearance.inkSecondary)
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 9)
        .frame(height: 28)
        .background(fill, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
        .contentShape(Rectangle())
        .opacity(item.disabled ? 0.38 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(item.checked ? .isSelected : [])
        .accessibilityAction { choose(item) }
    }

    private func choose(_ item: SumlineMenuItem) {
        guard item.disabled == false else { return }
        if item.children.isEmpty == false { openSub = item.id; return }
        close()
        item.action?()
    }

    private func move(_ step: Int) {
        let inSub = openSub != nil && subHovered != nil
        let list = (inSub ? items.first { $0.id == openSub }?.children ?? [] : items).filter { $0.isSeparator == false && $0.disabled == false }
        guard list.isEmpty == false else { return }
        let current = inSub ? subHovered : hovered
        let index = list.firstIndex { $0.id == current }.map { ($0 + step + list.count) % list.count } ?? (step > 0 ? 0 : list.count - 1)
        if inSub { subHovered = list[index].id } else { hovered = list[index].id; openSub = nil }
    }
}
