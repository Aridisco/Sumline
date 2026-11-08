import SwiftUI

/// The left pane while a template is being filled: one labelled field per `{{placeholder}}`.
struct TemplateFieldsView: View {
    let template: SumlineTemplate
    @Binding var values: [String: String]
    let onBack: () -> Void
    @FocusState private var focused: String?

    private var names: [String] { TemplateFiller.placeholders(in: template.text) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onBack) {
                Label("Templates", systemImage: "chevron.backward")
            }
            .buttonStyle(.plain)
            .foregroundStyle(SumlineAppearance.accent)
            .padding([.horizontal, .top], 16)
            .accessibilityIdentifier("backToTemplates")

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(template.title)
                        .font(.system(.title3, design: .serif).weight(.semibold))
                    ForEach(names, id: \.self) { name in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(name).font(.subheadline).foregroundStyle(SumlineAppearance.inkSecondary)
                            TextField(name, text: Binding(get: { values[name, default: ""] }, set: { values[name] = $0 }),
                                      prompt: Text(template.example?[name] ?? ""))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .focused($focused, equals: name)
                                .accessibilityLabel(name)
                                .accessibilityIdentifier("field-\(name)")
                        }
                    }
                    Text("Write a unit or currency with its number when it has one, like 950 EUR.")
                        .font(.caption)
                        .foregroundStyle(SumlineAppearance.inkSecondary)
                }
                .padding(16)
            }
        }
        // The fields are inserted after the list is torn down; focusing in the same pass finds nothing to focus.
        .task {
            try? await Task.sleep(for: .milliseconds(150))
            focused = names.first
        }
    }
}
