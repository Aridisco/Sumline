import SwiftUI

/// ⌘N: pick Blank (selected, so Return still makes an empty note) or a template, fill its fields, create the note.
struct TemplateGalleryView: View {
    let templates: TemplateStore
    /// The filled text, or nil for a blank note.
    let onCreate: (String?) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(CurrencyRateStore.self) private var rates
    @State private var selection: String? = Self.blankID
    @State private var filling: SumlineTemplate?
    @State private var values: [String: String] = [:]
    @State private var request = ""
    @State private var generating: Task<Void, Never>?
    @State private var message: String?
    @State private var aiAvailable = false
    private static let blankID = "blank"

    private var selected: SumlineTemplate? { templates.all.first { $0.id == selection } }

    var body: some View {
        VStack(spacing: 0) {
            if let filling { fields(for: filling) } else { chooser }
            Divider()
            footer.padding(12)
        }
        .frame(width: 680, height: 500)
        .onAppear { aiAvailable = SumlineAIService().availability() == .available }
        .onDisappear { generating?.cancel() }
    }

    private var chooser: some View {
        HStack(spacing: 0) {
            List(selection: $selection) {
                Label("Blank", systemImage: "doc").tag(Self.blankID)
                ForEach(SumlineTemplate.Category.allCases, id: \.self) { category in
                    let items = templates.all.filter { $0.category == category }
                    if items.isEmpty == false {
                        Section(category.title) {
                            ForEach(items) { template in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(template.title)
                                    if template.summary.isEmpty == false {
                                        Text(template.summary).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                    }
                                }
                                .tag(template.id)
                            }
                        }
                    }
                }
            }
            // Double-click or Return chooses; only your own templates can be deleted.
            .contextMenu(forSelectionType: String.self) { ids in
                if let id = ids.first, let template = templates.userTemplates.first(where: { $0.id == id }) {
                    Button("Delete Template", role: .destructive) {
                        templates.delete(template.id)
                        selection = Self.blankID
                    }
                }
            } primaryAction: { ids in
                if let id = ids.first { choose(id) }
            }
            .frame(width: 250)
            .accessibilityIdentifier("templateList")
            Divider()
            preview
        }
    }

    /// The template's text with the engine's results, as the note will show them.
    private var preview: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if let selected {
                    Text(selected.title).font(.title3.bold())
                    if selected.summary.isEmpty == false { Text(selected.summary).foregroundStyle(.secondary) }
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                        ForEach(CalculatorEngine(rates: rates.current).evaluate(document: selected.previewText)) { line in
                            GridRow {
                                Text(line.source.isEmpty ? " " : line.source)
                                    .fontWeight(line.source.hasPrefix("#") ? .semibold : .regular)
                                Text(line.displayResult ?? "")
                                    .foregroundStyle(SumlineAppearance.result)
                                    .gridColumnAlignment(.trailing)
                            }
                        }
                    }
                    .font(.system(.callout).monospacedDigit())
                    if selected.example != nil {
                        Text("Preview with example values. You’ll enter your own next.").font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("Blank").font(.title3.bold())
                    Text("An empty note.").foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Preview")
    }

    private func fields(for template: SumlineTemplate) -> some View {
        Form {
            Section {
                ForEach(TemplateFiller.placeholders(in: template.text), id: \.self) { name in
                    TextField(name, text: Binding(get: { values[name, default: ""] }, set: { values[name] = $0 }),
                              prompt: Text(template.example?[name] ?? ""))
                        .accessibilityLabel(name)
                        .accessibilityIdentifier("field-\(name)")
                }
            } header: {
                Text(template.title)
            } footer: {
                Text("Write a unit or currency with its number when it has one, like 950 EUR.")
            }
        }
        .formStyle(.grouped)
    }

    private var footer: some View {
        HStack {
            if filling == nil, aiAvailable {
                TextField("Describe a template to generate", text: $request)
                    .onSubmit(generate)
                    .disabled(generating != nil)
                if generating != nil {
                    ProgressView().controlSize(.small).accessibilityLabel("Generating a template")
                } else {
                    Button("Generate", action: generate)
                        .disabled(request.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            if let message { Text(message).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
            Spacer()
            if filling != nil { Button("Back") { filling = nil } }
            Button("Cancel", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            if let filling {
                Button("Create") { create(filling) }
                    .keyboardShortcut(.defaultAction)
                    .disabled(TemplateFiller.fill(filling.text, with: values) == nil)
                    .accessibilityIdentifier("createFromTemplate")
            } else {
                Button("Choose") { if let selection { choose(selection) } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(selection == nil)
                    .accessibilityIdentifier("chooseTemplate")
            }
        }
    }

    private func choose(_ id: String) {
        guard let template = templates.all.first(where: { $0.id == id }) else {
            onCreate(nil)
            return dismiss()
        }
        guard TemplateFiller.placeholders(in: template.text).isEmpty == false else {
            onCreate(template.text)
            return dismiss()
        }
        values = [:]
        filling = template
    }

    private func create(_ template: SumlineTemplate) {
        guard let text = TemplateFiller.fill(template.text, with: values) else { return }
        onCreate(text)
        dismiss()
    }

    private func generate() {
        let description = request.trimmingCharacters(in: .whitespaces)
        guard description.isEmpty == false, generating == nil else { return }
        message = nil
        generating = Task {
            defer { generating = nil }
            do {
                if let template = try await SumlineAIService().generateTemplate(description: description) {
                    let saved = templates.add(title: template.title, summary: template.summary, text: template.text, example: template.example)
                    selection = saved.id
                    request = ""
                    message = "Saved to My Templates."
                } else {
                    message = "Sumline couldn’t turn that into a template."
                }
            } catch is CancellationError {
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
