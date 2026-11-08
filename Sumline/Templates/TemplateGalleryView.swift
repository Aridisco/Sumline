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
                    .frame(width: 260)
                    .background(SumlineAppearance.sidebar)
                Rectangle().fill(SumlineAppearance.hairline).frame(width: 1)
                preview
            }
            Rectangle().fill(SumlineAppearance.hairline).frame(height: 1)
            footer
                .padding(12)
                .background(SumlineAppearance.canvas)
        }
        .frame(minWidth: 760, idealWidth: 820, minHeight: 520, idealHeight: 580)
        .foregroundStyle(SumlineAppearance.ink)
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
                searchField.padding(12)
                chooser
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(SumlineAppearance.inkSecondary).accessibilityHidden(true)
            TextField("Search templates", text: $query)
                .textFieldStyle(.plain)
                .onSubmit { if let selection { choose(selection) } }
                .onKeyPress(.downArrow) {
                    listFocused = true
                    return .handled
                }
                .accessibilityIdentifier("templateSearch")
        }
        .padding(8)
        .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(SumlineAppearance.hairline))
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
            if query.isEmpty { row("Blank", symbol: "doc").tag(Self.blankID) }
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
                    row(LocalizedStringKey(template.title), symbol: category.symbol).tag(template.id)
                }
            }
        }
    }

    private func row(_ title: LocalizedStringKey, symbol: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.callout)
                .foregroundStyle(SumlineAppearance.accent)
                .frame(width: 28, height: 28)
                .background(SumlineAppearance.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
                .accessibilityHidden(true)
            Text(title).lineLimit(2)
        }
    }

    // MARK: Right pane

    private var preview: some View {
        let template = filling ?? selected
        return TemplatePreviewView(
            title: template?.title ?? String(localized: "Blank"),
            summary: template?.summary ?? String(localized: "An empty note."),
            badges: badges(for: template),
            text: previewText(for: template)
        )
    }

    private func badges(for template: SumlineTemplate?) -> [String] {
        guard let template else { return [] }
        let count = TemplateFiller.placeholders(in: template.text).count
        let fields = switch count {
        case 0: String(localized: "Ready to use")
        case 1: String(localized: "1 field")
        default: String(localized: "\(count) fields")
        }
        return [template.category.title, fields]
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
                HStack(spacing: 6) {
                    Image(systemName: "sparkles").foregroundStyle(SumlineAppearance.accent).accessibilityHidden(true)
                    TextField("Describe a template to generate", text: $request)
                        .textFieldStyle(.plain)
                        .onSubmit(generate)
                        .disabled(generating != nil)
                    if generating != nil {
                        ProgressView().controlSize(.small).accessibilityLabel("Generating a template")
                    } else if request.trimmingCharacters(in: .whitespaces).isEmpty == false {
                        Button("Generate", action: generate).buttonStyle(.link)
                    }
                }
                .padding(8)
                .frame(maxWidth: 340)
                .background(SumlineAppearance.sidebar, in: Capsule())
            } else if filling != nil {
                Text("The preview uses example values until you fill the fields.")
                    .font(.caption)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
            }
            if let message { Text(message).font(.caption).foregroundStyle(SumlineAppearance.inkSecondary).lineLimit(2) }
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }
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
