import SwiftUI

/// ⌘N: pick Blank (selected, so Return still makes an empty note) or a template, fill its fields, create the note.
/// The right pane always shows the note as it will look; while filling, it updates with every keystroke.
struct TemplateGalleryView: View {
    let templates: TemplateStore
    /// The filled text, or nil for a blank note.
    let onCreate: (String?) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var selection: String? = Self.blankID
    @State private var filling: SumlineTemplate?
    @State private var values: [String: String] = [:]
    @State private var query = ""
    @State private var request = ""
    @State private var generating: Task<Void, Never>?
    @State private var message: String?
    @State private var aiAvailable = false
    /// The list starts focused so the arrow keys and Return work at once; Down from the search field returns to it.
    @FocusState private var listFocused: Bool
    private static let blankID = "blank"

    private var selected: SumlineTemplate? { templates.all.first { $0.id == selection } }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                sidebar
                    .frame(width: 248)
                    .background(SumlineAppearance.sidebar)
                Rectangle().fill(SumlineAppearance.hairline).frame(width: 1)
                preview
            }
            Rectangle().fill(SumlineAppearance.hairline).frame(height: 1)
            footer
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(SumlineAppearance.canvas)
        }
        .frame(minWidth: 760, idealWidth: 820, minHeight: 520, idealHeight: 580)
        .onAppear { aiAvailable = SumlineAIService().availability() == .available }
        .onDisappear { generating?.cancel() }
    }

    // MARK: Left pane

    @ViewBuilder
    private var sidebar: some View {
        if let filling {
            TemplateFieldsView(template: filling, values: $values) { self.filling = nil }
        } else {
            VStack(spacing: 0) {
                searchField
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
                chooser
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("Search templates", text: $query)
                .textFieldStyle(.plain)
                .onSubmit { if let selection { choose(selection) } }
                .onKeyPress(.downArrow) {
                    listFocused = true
                    return .handled
                }
                .accessibilityIdentifier("templateSearch")
            if query.isEmpty == false {
                Button("Clear Search", systemImage: "xmark.circle.fill") { query = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
    }

    private var filtered: [SumlineTemplate] {
        let words = query.split(separator: " ").map(String.init)
        guard words.isEmpty == false else { return templates.all }
        return templates.all.filter { template in
            words.allSatisfy { template.title.localizedCaseInsensitiveContains($0) || template.summary.localizedCaseInsensitiveContains($0) }
        }
    }

    private var chooser: some View {
        let items = filtered
        return List(selection: $selection) {
            if query.isEmpty { row("Blank", symbol: "square.and.pencil").tag(Self.blankID) }
            ForEach(SumlineTemplate.Category.allCases, id: \.self) { category in
                section(category, in: items)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .focused($listFocused)
        .defaultFocus($listFocused, true)
        .overlay {
            if items.isEmpty, query.isEmpty == false { ContentUnavailableView.search }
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
        .accessibilityIdentifier("templateList")
    }

    @ViewBuilder
    private func section(_ category: SumlineTemplate.Category, in items: [SumlineTemplate]) -> some View {
        let inCategory: [SumlineTemplate] = items.filter { $0.category == category }
        if inCategory.isEmpty == false {
            Section(category.title) {
                ForEach(inCategory) { (template: SumlineTemplate) in
                    row(LocalizedStringKey(template.title), symbol: template.symbol).tag(template.id)
                }
            }
        }
    }

    /// A system sidebar row: the list tints the glyph with the clay accent and turns it white when selected.
    private func row(_ title: LocalizedStringKey, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .lineLimit(1)
            .padding(.vertical, 2)
    }

    // MARK: Right pane

    private var preview: some View {
        let template = filling ?? selected
        return TemplatePreviewView(
            title: template?.title ?? String(localized: "Blank"),
            summary: template?.summary ?? String(localized: "An empty note."),
            category: template?.category,
            fields: template.map { TemplateFiller.placeholders(in: $0.text) } ?? [],
            filled: filling == nil ? [] : Set(values.filter { $0.value.trimmingCharacters(in: .whitespaces).isEmpty == false }.keys),
            text: previewText(for: template)
        )
    }

    /// While filling, typed values replace the example's one by one, so the preview fills in as you type.
    private func previewText(for template: SumlineTemplate?) -> String? {
        guard let template else { return nil }
        guard filling != nil else { return template.previewText }
        let typed = values.filter { $0.value.trimmingCharacters(in: .whitespaces).isEmpty == false }
        return TemplateFiller.fill(template.text, with: (template.example ?? [:]).merging(typed) { _, new in new }) ?? template.text
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 10) {
            if filling == nil, aiAvailable {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles").foregroundStyle(SumlineAppearance.accent).accessibilityHidden(true)
                    TextField("Describe a template to generate", text: $request)
                        .textFieldStyle(.plain)
                        .onSubmit(generate)
                        .disabled(generating != nil)
                    if generating != nil {
                        ProgressView().controlSize(.small).accessibilityLabel("Generating a template")
                    } else {
                        let isEmpty = request.trimmingCharacters(in: .whitespaces).isEmpty
                        Button("Generate", systemImage: "arrow.up.circle.fill", action: generate)
                            .labelStyle(.iconOnly)
                            .buttonStyle(.plain)
                            .font(.title3)
                            .foregroundStyle(isEmpty ? AnyShapeStyle(.quaternary) : AnyShapeStyle(SumlineAppearance.accent))
                            .disabled(isEmpty)
                            .help("Generate")
                    }
                }
                .padding(.leading, 10)
                .padding(.trailing, 6)
                .frame(width: 340, height: 32)
                .background(.quaternary.opacity(0.6), in: Capsule())
            } else if filling != nil {
                Label("Example values fill in until you type your own.", systemImage: "info.circle")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            if let message {
                Text(message).font(.callout).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }
                .buttonStyle(.glass)
                .controlSize(.large)
                .keyboardShortcut(.cancelAction)
            if let filling {
                Button("Create") { create(filling) }
                    .primaryStyle()
                    .keyboardShortcut(.defaultAction)
                    .disabled(TemplateFiller.fill(filling.text, with: values) == nil)
                    .accessibilityIdentifier("createFromTemplate")
            } else {
                Button(selection == Self.blankID ? "Create Blank Note" : "Use Template") { if let selection { choose(selection) } }
                    .primaryStyle()
                    .keyboardShortcut(.defaultAction)
                    .disabled(selection == nil)
                    .accessibilityIdentifier("chooseTemplate")
            }
        }
    }

    // MARK: Actions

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
                    query = ""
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

private extension View {
    /// The one filled button of the sheet: clay glass, large.
    func primaryStyle() -> some View {
        buttonStyle(.glassProminent).tint(SumlineAppearance.accent).controlSize(.large)
    }
}
