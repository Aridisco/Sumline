import SwiftUI

/// The left pane while a template is being filled: one labelled field per `{{placeholder}}`.
struct TemplateFieldsView: View {
    let template: SumlineTemplate
    @Binding var values: [String: String]
    let onBack: () -> Void
    @FocusState private var focused: String?

    private var names: [String] { TemplateFiller.placeholders(in: template.text) }

    private var progress: String {
        let done = names.filter { values[$0]?.trimmingCharacters(in: .whitespaces).isEmpty == false }.count
        return String(localized: "\(done) of \(names.count) filled")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onBack) {
                Label("Templates", systemImage: "chevron.backward")
                    .font(.callout.weight(.medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(SumlineAppearance.accent)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .accessibilityIdentifier("backToTemplates")

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.title)
                            .font(.system(.title3, design: .serif).weight(.semibold))
                        Text(progress)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                    }
                    ForEach(names, id: \.self) { name in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(name).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                            TextField(name, text: Binding(get: { values[name, default: ""] }, set: { values[name] = $0 }),
                                      prompt: Text(template.example?[name] ?? ""))
                                .labelsHidden()
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.large)
                                .focused($focused, equals: name)
                                .accessibilityLabel(name)
                                .accessibilityIdentifier("field-\(name)")
                        }
                    }
                    Label("Write a unit or currency with its number, like 950 EUR.", systemImage: "lightbulb")
                        .font(.caption)
                        .foregroundStyle(.secondary)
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
