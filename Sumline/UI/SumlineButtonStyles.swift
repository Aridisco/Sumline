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
