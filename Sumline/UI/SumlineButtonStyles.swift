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

/// Toolbar icons with a fill on hover, press or while selected.
struct SumlineToolbarButtonStyle: ButtonStyle {
    var isOn = false
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .labelStyle(.iconOnly)
            // On: ink with the lime fill; the icon's own bar carries the lime (sheet R11).
            .foregroundStyle(isOn ? SumlineAppearance.ink : SumlineAppearance.inkSecondary)
            .frame(width: 36, height: 36) // 24 pt icon + 6 pt around it
            .background(fill(pressed: configuration.isPressed), in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.large))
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

struct InspectorToggle: View {
    let isPresented: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label { Text("Inspector") } icon: { SumlineIcon(name: "IconInspector", accent: isPresented) }
        }
        .buttonStyle(SumlineToolbarButtonStyle(isOn: isPresented))
        // Align to the other toolbar controls.
        .padding(.trailing, 2)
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


/// A Sumline icon (24 grid, the logo's dash as its bar). Active, the bar turns lime and the rest keeps its colour (sheet R11).
struct SumlineIcon: View {
    let name: String
    var accent = false
    var size: CGFloat = 24

    var body: some View {
        ZStack {
            Image(name).resizable()
            if accent {
                Image(name + "Bar").resizable().foregroundStyle(SumlineAppearance.mark)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
