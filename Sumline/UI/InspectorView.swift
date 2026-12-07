import SwiftUI

/// The right-hand column: the variable on the caret's line, the lines that use it, and every variable in the note.
/// Read-only: values come from the engine's lines; a click moves the caret to the line.
struct InspectorView: View {
    let text: String
    let lines: [CalculationLine]
    let caretLine: Int
    let onJump: (Int) -> Void
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @AppStorage(SumlineSettings.notationKey) private var notation = NumberNotation.standard.rawValue

    var body: some View {
        let variables = NoteVariables(text: text, functionLibrary: SumlineSettings.functionLibrary)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let name = variables.focusedName(onLine: caretLine), let definition = variables.definition(of: name, at: caretLine) {
                    focused(definition)
                    rule
                    uses(of: definition, in: variables)
                    rule
                }
                all(variables)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(SumlineAppearance.sidebar)
        .accessibilityIdentifier("inspector")
    }

    private func focused(_ definition: NoteVariables.Definition) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            header("Variable")
            Text(definition.name)
                .font(mono(22, .semibold))
                .foregroundStyle(Color(nsColor: SumlineAppearance.syntaxColor(for: .variable)))
                .padding(.top, 4)
            Text(value(at: definition.line) ?? "—")
                .font(mono(14))
            Button("Defined on line \(definition.line + 1)") { onJump(definition.line) }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(SumlineAppearance.inkSecondary)
        }
    }

    @ViewBuilder
    private func uses(of definition: NoteVariables.Definition, in variables: NoteVariables) -> some View {
        let lineNumbers = variables.uses[definition.name.lowercased()] ?? []
        VStack(alignment: .leading, spacing: 4) {
            header(lineNumbers.isEmpty ? "Not used yet" : lineNumbers.count == 1 ? "Used in 1 line" : "Used in \(lineNumbers.count) lines")
                .padding(.bottom, 4)
            ForEach(lineNumbers, id: \.self) { line in
                let label = variables.definitions.first { $0.line == line }?.name ?? source(at: line)
                Button { onJump(line) } label: {
                    HStack(spacing: 8) {
                        Text(label).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(value(at: line) ?? "").foregroundStyle(SumlineAppearance.inkSecondary).lineLimit(1)
                    }
                    .font(mono(13))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Line \(line + 1): \(label), \(value(at: line) ?? "")")
            }
        }
    }

    private func all(_ variables: NoteVariables) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            header("In this note")
            if variables.latestDefinitions.isEmpty {
                Text("No variables yet")
                    .font(.callout)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
            }
            ForEach(variables.latestDefinitions, id: \.line) { definition in
                Button { onJump(definition.line) } label: {
                    HStack(spacing: 8) {
                        Text(definition.name)
                            .font(mono(13, SumlineAppearance.variableWeight))
                            .foregroundStyle(Color(nsColor: SumlineAppearance.syntaxColor(for: .variable)))
                        Spacer(minLength: 8)
                        Text(value(at: definition.line) ?? "—")
                            .font(mono(13))
                            .foregroundStyle(SumlineAppearance.inkSecondary)
                    }
                    .lineLimit(1)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(definition.name), \(value(at: definition.line) ?? ""), line \(definition.line + 1)")
            }
        }
    }

    private var rule: some View {
        Rectangle().fill(SumlineAppearance.hairline).frame(height: 1).accessibilityHidden(true)
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.caption)
            .foregroundStyle(SumlineAppearance.inkSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func mono(_ size: CGFloat, _ weight: SumlineAppearance.Weight = .regular) -> Font {
        Font(SumlineAppearance.editorFont(size: size, weight: weight) as CTFont)
    }

    private func value(at line: Int) -> String? {
        guard lines.indices.contains(line) else { return nil }
        return lines[line].formattedResult(precision: precision, notation: NumberNotation(rawValue: notation) ?? .standard)
    }

    private func source(at line: Int) -> String {
        lines.indices.contains(line) ? lines[line].source.trimmingCharacters(in: .whitespaces) : ""
    }
}
