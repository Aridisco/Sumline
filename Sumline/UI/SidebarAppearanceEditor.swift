import AppKit
import SwiftUI

/// The icon of a note or folder row: an emoji if one is set, otherwise a tinted SF Symbol.
/// `pulse` plays a small bounce each time it changes; Reduce Motion turns that off.
struct SidebarItemIcon: View {
    let appearance: SidebarItemAppearance?
    let defaultSymbol: String
    var pulse = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let emoji = appearance?.emoji, !emoji.isEmpty {
            Text(emoji)
                .keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? 0 : pulse) { view, scale in
                    view.scaleEffect(scale)
                } keyframes: { _ in
                    LinearKeyframe(1.3, duration: 0.1)
                    SpringKeyframe(1.0, duration: 0.35, spring: .bouncy)
                }
        } else {
            Image(systemName: appearance?.symbol ?? defaultSymbol)
                .foregroundStyle(SumlineAppearance.sidebarItemTint(appearance?.color))
                .symbolEffect(.bounce.up.byLayer, options: .nonRepeating, value: reduceMotion ? 0 : pulse)
        }
    }
}

enum SidebarSymbols {
    static let categories: [(title: LocalizedStringKey, symbols: [String])] = [
        ("General", ["folder", "doc.text", "bookmark", "star", "heart", "flag", "tag", "pin", "paperclip", "lightbulb"]),
        ("Money", ["creditcard", "banknote", "dollarsign.circle", "eurosign.circle", "chart.bar", "chart.pie", "percent", "cart", "bag", "gift"]),
        ("Work", ["briefcase", "building.2", "calendar", "clock", "envelope", "phone", "laptopcomputer", "wrench.and.screwdriver", "hammer", "graduationcap"]),
        ("Travel", ["airplane", "car", "bus", "tram", "bicycle", "map", "globe", "suitcase", "tent", "fuelpump"]),
        ("Home", ["house", "fork.knife", "cup.and.saucer", "leaf", "flame", "bed.double", "key", "sparkles", "pawprint", "music.note"]),
        ("Leisure", ["gamecontroller", "sportscourt", "camera", "paintpalette", "book", "film", "headphones", "trophy", "figure.run", "balloon"]),
    ]

    static var all: [String] { categories.flatMap(\.symbols) }

    static let emoji = [
        "📁", "📂", "🗂️", "📝", "📒", "📚", "💼", "🧾", "💰", "💶",
        "💳", "📈", "🛒", "🏠", "✈️", "🚗", "🧳", "🗺️", "🍽️", "☕️",
        "🎁", "🎉", "⭐️", "❤️", "🔥", "💡", "🎯", "🏆", "🎓", "🎮",
        "🎵", "📷", "🌱", "🌍", "⚽️", "🐶", "🔧", "📅", "⏰", "🧮",
    ]

    /// The first emoji in `text`, so typing or pasting more than one still leaves a single icon.
    static func firstEmoji(in text: String) -> String? {
        text.first { character in
            character.unicodeScalars.contains { $0.properties.isEmojiPresentation }
                || (character.unicodeScalars.first.map { $0.properties.isEmoji && $0.value > 0xFF } ?? false)
        }.map(String.init)
    }
}

/// The popover of a sidebar row: every choice is saved at once, so the row itself is the preview.
struct SidebarAppearancePopover: View {
    let initial: SidebarItemAppearance?
    let onChange: (SidebarItemAppearance?) -> Void
    @State private var appearance = SidebarItemAppearance()
    @State private var mode = Mode.symbol
    @State private var query = ""
    @State private var typedEmoji = ""
    @FocusState private var searchFocused: Bool
    @Namespace private var tabHighlight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Mode: Hashable { case symbol, emoji }

    private var switchAnimation: Animation { reduceMotion ? .easeInOut(duration: 0.15) : .smooth(duration: 0.28) }

    private func select(_ value: Mode) {
        guard value != mode else { return }
        withAnimation(switchAnimation) { mode = value }
    }

    // The popover keeps one size: resizing an NSPopover window cannot be animated in step with its content.
    // Instead the Emoji grid grows into the space the colors leave, and both grids stay mounted so a quick
    // second tap reverses the motion from where it is.
    private static let gridHeight: CGFloat = 168
    private static let colorsHeight: CGFloat = 88
    private static let sectionGap: CGFloat = 8
    private var slide: CGFloat { reduceMotion ? 0 : 14 }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 8)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            searchField
            HStack {
                HStack(spacing: 2) {
                    tab("Symbols", .symbol)
                    tab("Emoji", .emoji)
                }
                .padding(2)
                .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.hairline))
                .accessibilityElement(children: .contain)
                .accessibilityLabel("Icon type")
                Spacer()
                Button("Reset") {
                    update { $0 = SidebarItemAppearance() }
                    select(.symbol)
                    query = ""
                }
                .buttonStyle(.plain)
                .font(.callout)
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .disabled(appearance == SidebarItemAppearance())
            }
            ZStack(alignment: .top) {
                ScrollView { symbolGrid }
                    .frame(height: Self.gridHeight)
                    .scrollIndicators(.hidden)
                    .opacity(mode == .symbol ? 1 : 0)
                    .offset(x: mode == .symbol ? 0 : -slide)
                    .allowsHitTesting(mode == .symbol)
                    .accessibilityHidden(mode != .symbol)
                ScrollView { emojiGrid }
                    .frame(height: mode == .emoji ? Self.gridHeight + Self.sectionGap + Self.colorsHeight : Self.gridHeight)
                    .scrollIndicators(.hidden)
                    .opacity(mode == .emoji ? 1 : 0)
                    .offset(x: mode == .emoji ? 0 : slide)
                    .allowsHitTesting(mode == .emoji)
                    .accessibilityHidden(mode != .emoji)
                VStack(alignment: .leading, spacing: Self.sectionGap) {
                    Divider().overlay(SumlineAppearance.hairline)
                    colors
                }
                .frame(height: Self.colorsHeight, alignment: .top)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .opacity(mode == .symbol ? 1 : 0)
                .offset(y: mode == .symbol || reduceMotion ? 0 : 6)
                .allowsHitTesting(mode == .symbol)
                .accessibilityHidden(mode != .symbol)
            }
            .frame(height: Self.gridHeight + Self.sectionGap + Self.colorsHeight)
            .clipped()
            .animation(switchAnimation, value: mode)
        }
        .foregroundStyle(SumlineAppearance.ink)
        .padding(12)
        .frame(width: 320)
        .background(SumlineAppearance.sidebar)
        .onAppear {
            appearance = initial ?? SidebarItemAppearance()
            mode = appearance.emoji == nil ? .symbol : .emoji
        }
    }

    /// Applies a change to the local copy and saves it, so the row behind the popover updates and bounces.
    private func update(_ change: (inout SidebarItemAppearance) -> Void) {
        change(&appearance)
        onChange(appearance == SidebarItemAppearance() ? nil : appearance)
    }

    private func tab(_ title: LocalizedStringKey, _ value: Mode) -> some View {
        let selected = mode == value
        return Button { select(value) } label: {
            Text(title)
                .font(.caption)
                .foregroundStyle(selected ? SumlineAppearance.ink : SumlineAppearance.inkSecondary)
                .padding(.horizontal, 12)
                .frame(height: 24)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium - 2)
                            .fill(SumlineAppearance.selection.opacity(0.16))
                            .matchedGeometryEffect(id: "tab", in: tabHighlight)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Search

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .accessibilityHidden(true)
            TextField("Search icons", text: $query)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .onChange(of: query) { if !query.isEmpty { select(.symbol) } }
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.hairline))
    }

    // MARK: Icons

    private var symbolGrid: some View {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        let categories = SidebarSymbols.categories.compactMap { category -> (LocalizedStringKey, [String])? in
            let symbols = needle.isEmpty ? category.symbols : category.symbols.filter { $0.contains(needle) }
            return symbols.isEmpty ? nil : (category.title, symbols)
        }
        return VStack(alignment: .leading, spacing: 8) {
            if categories.isEmpty {
                Text("No icons match")
                    .font(.callout)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
            }
            ForEach(categories, id: \.1[0]) { title, symbols in
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.caption).foregroundStyle(SumlineAppearance.inkSecondary)
                    LazyVGrid(columns: columns, spacing: 2) {
                        ForEach(symbols, id: \.self) { symbolButton($0) }
                    }
                }
            }
        }
    }

    private var emojiGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Type or paste an emoji", text: $typedEmoji)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 8)
                    .frame(height: 30)
                    .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).stroke(SumlineAppearance.hairline))
                    .onChange(of: typedEmoji) {
                        guard let emoji = SidebarSymbols.firstEmoji(in: typedEmoji) else { return }
                        choose(emoji: emoji)
                        typedEmoji = ""
                    }
                Button("Emoji & Symbols", systemImage: "face.smiling") {
                    NSApp.orderFrontCharacterPalette(nil)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .help("Emoji & Symbols")
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(SidebarSymbols.emoji, id: \.self) { emojiButton($0) }
            }
        }
    }

    private func symbolButton(_ symbol: String) -> some View {
        cell(selected: appearance.symbol == symbol && appearance.emoji == nil, title: LocalizedStringKey(symbol)) {
            update { $0.symbol = symbol; $0.emoji = nil }
        } content: {
            Image(systemName: symbol)
        }
    }

    private func emojiButton(_ emoji: String) -> some View {
        cell(selected: appearance.emoji == emoji, title: LocalizedStringKey(emoji)) {
            choose(emoji: emoji)
        } content: {
            Text(emoji).font(.title3)
        }
    }

    private func choose(emoji: String) {
        update { $0.emoji = emoji; $0.symbol = nil }
    }

    private func cell(selected: Bool, title: LocalizedStringKey, action: @escaping () -> Void,
                      @ViewBuilder content: () -> some View) -> some View {
        Button(action: action) {
            content()
                .foregroundStyle(selected ? SumlineAppearance.accent : SumlineAppearance.ink)
                .frame(maxWidth: .infinity, minHeight: 32)
                .background(selected ? SumlineAppearance.selection.opacity(0.16) : .clear,
                            in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium)
                            .stroke(SumlineAppearance.accent, lineWidth: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Color

    private var colors: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Color").font(.caption.weight(.semibold)).foregroundStyle(SumlineAppearance.inkSecondary)
                Spacer()
                Text(LocalizedStringKey(appearance.color?.capitalized ?? "Default"))
                    .font(.caption)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
            }
            LazyVGrid(columns: columns, spacing: 2) {
                colorButton(nil, title: "Default")
                ForEach(SumlineAppearance.sidebarTints, id: \.name) { tint in
                    colorButton(tint.name, title: LocalizedStringKey(tint.name.capitalized))
                }
            }
        }
    }

    private func colorButton(_ tint: String?, title: LocalizedStringKey) -> some View {
        let selected = appearance.color == tint
        let fill = SumlineAppearance.sidebarItemTint(tint)
        return Button {
            update { $0.color = tint }
        } label: {
            ZStack {
                if tint == nil {
                    Circle().strokeBorder(fill, lineWidth: 1.5)
                } else {
                    Circle().fill(fill)
                }
                if selected {
                    Circle().stroke(fill, lineWidth: 1.5).padding(-3)
                }
            }
            .frame(width: 18, height: 18)
            .frame(maxWidth: .infinity, minHeight: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
