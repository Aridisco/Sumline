import SwiftUI

/// The one filled action of a sheet: lime ground, graphite label (8:1 on the light lime, 12:1 on the full lime).
struct SumlinePrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Color(nsColor: SumlineAppearance.graphite))
            .padding(.horizontal, 16)
            .frame(height: 34)
            .background(SumlineAppearance.mark, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}

/// Every other sheet action: a hairline outline on the sheet's own ground.
struct SumlineSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(SumlineAppearance.ink)
            .padding(.horizontal, 14)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).fill(SumlineAppearance.sidebar.opacity(configuration.isPressed ? 1 : 0)))
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).strokeBorder(SumlineAppearance.hairline))
    }
}

/// Toolbar icons without glass. Hover, press and the "on" state fill a rectangle concentric with the window's corner.
struct SumlineToolbarButtonStyle: ButtonStyle {
    var isOn = false
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            .foregroundStyle(isOn ? SumlineAppearance.accent : SumlineAppearance.inkSecondary)
            .frame(width: 36, height: 36) // 24 pt icon + 6 pt around it
            // The window's corner is about 16 pt and the button sits 6 pt in from it: 16 − 6 = 10 keeps them concentric.
            .background(fill(pressed: configuration.isPressed), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
            // The toolbar centres its items 26 pt down; holding the button to the top of a 40 pt row puts it 6 pt from the edge.
            .frame(height: 40, alignment: .top)
            .onHover { isHovering = $0 }
    }

    private func fill(pressed: Bool) -> Color {
        if isOn { return SumlineAppearance.selection.opacity(pressed ? 0.24 : 0.16) }
        return SumlineAppearance.ink.opacity(pressed ? 0.12 : isHovering ? 0.07 : 0)
    }
}

/// Shows or hides the inspector. Sits in the window toolbar while the inspector is closed and in the inspector's
/// own toolbar while it is open, so the actions over the editor travel with the column as it opens and closes.
struct InspectorToggle: View {
    @Binding var isPresented: Bool

    var body: some View {
        Button { isPresented.toggle() } label: {
            Label("Inspector", image: "IconInspector")
        }
        .buttonStyle(SumlineToolbarButtonStyle(isOn: isPresented))
        // The system leaves less room on the right than above; this evens them so the corner stays concentric.
        .padding(.trailing, 2)
        .keyboardShortcut("i", modifiers: [.command, .option])
        .help(isPresented ? "Hide the inspector (⌥⌘I)" : "Show the inspector (⌥⌘I)")
        .accessibilityAddTraits(isPresented ? .isSelected : [])
        .accessibilityIdentifier("toggleInspector")
    }
}

/// A key cap inside a button label (`↩`, `esc`).
struct KeyCap: View {
    let key: String

    var body: some View {
        Text(key)
            .font(Font(SumlineAppearance.editorFont(size: 11) as CTFont))
            .padding(.horizontal, 5)
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small).strokeBorder(.foreground.opacity(0.6)))
            .accessibilityHidden(true)
    }
}

/// The torn bottom edge of a receipt: a row of downward teeth.
struct ReceiptEdge: Shape {
    var tooth: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = max(1, Int((rect.width / tooth).rounded()))
        let step = rect.width / CGFloat(count)
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        for index in 0..<count {
            let x = rect.minX + CGFloat(index) * step
            path.addLine(to: CGPoint(x: x + step / 2, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + step, y: rect.minY))
        }
        path.closeSubpath()
        return path
    }
}

/// A horizontal line through the middle of its frame, for a receipt's dashed cuts.
struct ReceiptCut: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}
