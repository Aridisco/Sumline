import SwiftUI

/// ⌘N: categories on the left, every template as a small receipt in the middle, the chosen one as a large receipt
/// on the right. Its fields are filled right on the receipt and the results below update with each keystroke.
/// Blank starts selected, so Return still makes an empty note.
struct TemplateGalleryView: View {
    let templates: TemplateStore
    let workspaceWidth: CGFloat
    /// The filled text, or nil for a blank note.
    let onCreate: (String?) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(CurrencyRateStore.self) private var rates
    @AppStorage(SumlineSettings.precisionKey) private var precision = SumlineSettings.defaultPrecision
    @State private var selection: String? = Self.blankID
    /// nil shows every category.
    @State private var category: SumlineTemplate.Category?
    @State private var values: [String: String] = [:]
    @State private var query = ""
    @State private var request = ""
    @State private var generating: Task<Void, Never>?
    @State private var message: String?
    @State private var aiAvailable = false
    @FocusState private var focusedField: String?
    @FocusState private var gridFocused: Bool
    private static let blankID = "blank"

    private var galleryWidth: CGFloat { min(max(workspaceWidth, 760), 1200) }
    private var isCompact: Bool { galleryWidth < 1000 }
    private var gridColumnCount: Int { galleryWidth < 900 ? 1 : 2 }

    private var selected: SumlineTemplate? { templates.all.first { $0.id == selection } }
    private var fields: [String] { selected.map { TemplateFiller.placeholders(in: $0.text) } ?? [] }

    var body: some View {
        HStack(spacing: 0) {
            categories
                .frame(width: isCompact ? galleryWidth * 0.22 : 252)
                .background(SumlineAppearance.sidebar)
            rule(vertical: true)
            receipts
                .frame(width: isCompact ? galleryWidth * 0.31 : 392)
            rule(vertical: true)
            detail
        }
        .background(SumlineAppearance.canvas)
        .foregroundStyle(SumlineAppearance.ink)
        .frame(width: galleryWidth)
        .frame(minHeight: 460, idealHeight: 640)
        .onAppear { aiAvailable = SumlineAIService().availability() == .available }
        .onDisappear { generating?.cancel() }
        .onChange(of: visible) { _, ids in
            if selection.map(ids.contains) != true { selection = ids.first }
        }
        .onChange(of: selection) {
            focusedField = nil
            values = [:]
        }
    }

    // MARK: Categories

    private var categories: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(SumlineAppearance.inkSecondary).accessibilityHidden(true)
                TextField("Search templates", text: $query)
                    .textFieldStyle(.plain)
                    // The sheet opens with focus here: Return still does what the main button does.
                    .onSubmit(primaryAction)
                    .accessibilityLabel("Search templates")
                    .accessibilityIdentifier("templateSearch")
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(SumlineAppearance.canvas, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
            .padding(.bottom, 12)

            categoryRow(nil, title: "All", icon: "IconAll", count: templates.all.count + 1)
            ForEach(SumlineTemplate.Category.allCases, id: \.self) { category in
                let count = templates.all.filter { $0.category == category }.count
                if count > 0 { categoryRow(category, title: LocalizedStringKey(category.title), icon: category.icon, count: count) }
            }
            Spacer()
        }
        .padding(12)
        .padding(.top, 8)
    }

    private func categoryRow(_ value: SumlineTemplate.Category?, title: LocalizedStringKey, icon: String, count: Int) -> some View {
        let isOn = category == value
        return Button { category = value } label: {
            HStack(spacing: 10) {
                Image(icon)
                    .resizable()
                    .frame(width: 18, height: 18)
                    .foregroundStyle(isOn ? SumlineAppearance.accent : SumlineAppearance.inkSecondary)
                Text(title).font(.callout).lineLimit(isCompact ? 3 : 1).minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                Text("\(count)")
                    .font(Font(SumlineAppearance.editorFont(size: 11) as CTFont))
                    .foregroundStyle(SumlineAppearance.inkTertiary)
            }
            .foregroundStyle(isOn ? SumlineAppearance.ink : SumlineAppearance.inkSecondary)
            .padding(.horizontal, 10)
            .frame(minHeight: 34)
            .background(isOn ? SumlineAppearance.selection.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    // MARK: Small receipts

    /// Blank first (when it fits the filter), then the templates in gallery order.
    private var visible: [String] {
        let words = query.split(separator: " ").map(String.init)
        let matching = templates.all.filter { template in
            (category == nil || template.category == category) &&
                words.allSatisfy { template.title.localizedCaseInsensitiveContains($0) || template.summary.localizedCaseInsensitiveContains($0) }
        }
        return (category == nil && words.isEmpty ? [Self.blankID] : []) + matching.map(\.id)
    }

    private var receipts: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("New from template")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: gridColumnCount), spacing: 18) {
                        ForEach(visible, id: \.self) { id in miniReceipt(id).id(id) }
                    }
                    .padding(.horizontal, isCompact ? 12 : 20)
                    .padding(.bottom, 20)
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Templates")
                }
                .focusable()
                .focused($gridFocused)
                .focusEffectDisabled()
                .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
                    move(by: [.leftArrow: -1, .rightArrow: 1, .upArrow: -gridColumnCount, .downArrow: gridColumnCount][press.key] ?? 0)
                    return .handled
                }
                .onKeyPress(.return) {
                    primaryAction()
                    return .handled
                }
                .onChange(of: selection) {
                    if let selection { scroll.scrollTo(selection) }
                }
                .overlay {
                    if visible.isEmpty {
                        SearchEmptyState(query: query)
                            .accessibilityIdentifier("templateNoResults")
                    }
                }
            }
            if aiAvailable { generator }
        }
    }

    private func miniReceipt(_ id: String) -> some View {
        let template = templates.all.first { $0.id == id }
        let isOn = selection == id
        let names = template.map { TemplateFiller.placeholders(in: $0.text) } ?? []
        return Button {
            selection = id
            gridFocused = true
        } label: {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(template?.title ?? String(localized: "Blank"))
                        .font(Font(SumlineAppearance.editorFont(size: 12, weight: .semibold) as CTFont))
                        .lineLimit(2)
                        .padding(.bottom, 4)
                    dashedRule
                    if template == nil {
                        Text("An empty note.").foregroundStyle(SumlineAppearance.inkSecondary)
                    }
                    ForEach(names.prefix(3), id: \.self) { name in
                        HStack(spacing: 6) {
                            Text(name).lineLimit(1)
                            Spacer(minLength: 2)
                            Text(template?.example?[name] ?? "").foregroundStyle(SumlineAppearance.inkSecondary).lineLimit(1)
                        }
                    }
                }
                .font(Font(SumlineAppearance.editorFont(size: 11) as CTFont))
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
                .background(SumlineAppearance.paper, in: UnevenRoundedRectangle(topLeadingRadius: SumlineAppearance.Radius.small, topTrailingRadius: SumlineAppearance.Radius.small))
                ReceiptEdge(tooth: 10).fill(SumlineAppearance.paper).frame(height: 5)
            }
            .environment(\.colorScheme, .light)
            .foregroundStyle(SumlineAppearance.ink)
            .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium).strokeBorder(SumlineAppearance.accent, lineWidth: 2).padding(-4).opacity(isOn ? 1 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(template?.title ?? String(localized: "Blank"))
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier("template-\(id)")
        .contextMenu {
            if let template, template.isBuiltIn == false {
                Button("Delete Template", systemImage: "trash", role: .destructive) {
                    templates.delete(template.id)
                }
                .labelStyle(.titleAndIcon)
            }
        }
    }

    private func move(by offset: Int) {
        let ids = visible
        guard let selection, let index = ids.firstIndex(of: selection) else { return self.selection = ids.first }
        self.selection = ids[min(max(index + offset, 0), ids.count - 1)]
    }

    private var generator: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image("IconSuggest").resizable().frame(width: 16, height: 16).foregroundStyle(SumlineAppearance.accent).accessibilityHidden(true)
                TextField("Describe a template to generate", text: $request)
                    .textFieldStyle(.plain)
                    .onSubmit(generate)
                    .disabled(generating != nil)
                    .accessibilityLabel("Describe a template to generate")
                if generating != nil {
                    ProgressView().controlSize(.small).accessibilityLabel("Generating a template")
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(SumlineAppearance.sidebar, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.medium))
            if let message {
                Text(message).font(.caption).foregroundStyle(SumlineAppearance.inkSecondary).lineLimit(2)
            }
        }
        .padding(16)
        .overlay(alignment: .top) { rule(vertical: false) }
    }

    // MARK: Large receipt

    private var detail: some View {
        ScrollView {
            VStack(spacing: 24) {
                if selection != nil {
                    receipt
                        .environment(\.colorScheme, .light)
                        .frame(maxWidth: 460)
                }
                actions.frame(maxWidth: 460)
            }
            .padding(.horizontal, isCompact ? 16 : 28)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity)
        }
    }

    /// Typed values replace the example's one by one, so the results fill in as you type.
    private var filledText: String? {
        guard let selected else { return nil }
        let typed = values.filter { $0.value.trimmingCharacters(in: .whitespaces).isEmpty == false }
        return TemplateFiller.fill(selected.text, with: (selected.example ?? [:]).merging(typed) { _, new in new })
    }

    private var isComplete: Bool {
        guard let selected else { return true }
        return TemplateFiller.fill(selected.text, with: values) != nil
    }

    private var receipt: some View {
        let rows = selected.flatMap { template in
            filledText.map { TemplateReceipt.rows(template: template.text, lines: CalculatorEngine(rates: rates.current).evaluate(document: $0), precision: precision) }
        } ?? []
        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline) {
                    Text(selected?.title ?? String(localized: "Blank"))
                        .font(Font(SumlineAppearance.editorFont(size: 18, weight: .semibold) as CTFont))
                    Spacer()
                    if let selected {
                        Image(selected.category.icon).resizable().frame(width: 16, height: 16)
                            .foregroundStyle(Color(nsColor: SumlineAppearance.limeLight))
                            .accessibilityHidden(true)
                    }
                }
                Text(selected?.summary ?? String(localized: "An empty note."))
                    .font(.callout)
                    .foregroundStyle(SumlineAppearance.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                if fields.isEmpty == false {
                    dashedRule.padding(.vertical, 16)
                    VStack(spacing: 10) { ForEach(fields, id: \.self, content: field) }
                }
                if rows.isEmpty == false {
                    dashedRule.padding(.vertical, 16)
                    VStack(spacing: 6) { ForEach(rows, content: receiptRow) }
                        // Until every field is typed, the results still lean on the example: they stay quieter.
                        .foregroundStyle(isComplete ? SumlineAppearance.ink : SumlineAppearance.inkSecondary)
                }
            }
            .font(Font(SumlineAppearance.editorFont(size: 15) as CTFont))
            .padding(.horizontal, 26)
            .padding(.top, 24)
            .padding(.bottom, 20)
            .background(SumlineAppearance.paper, in: UnevenRoundedRectangle(topLeadingRadius: SumlineAppearance.Radius.small, topTrailingRadius: SumlineAppearance.Radius.small))
            ReceiptEdge(tooth: 14).fill(SumlineAppearance.paper).frame(height: 7)
        }
        .foregroundStyle(SumlineAppearance.ink)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Preview")
    }

    private func field(_ name: String) -> some View {
        let isFocused = focusedField == name
        return HStack(spacing: 12) {
            Text(name)
                .font(Font(SumlineAppearance.editorFont(size: 15, weight: SumlineAppearance.variableWeight) as CTFont))
                .foregroundStyle(Color(nsColor: SumlineAppearance.syntaxColor(for: .variable)))
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField(name, text: Binding(get: { values[name, default: ""] }, set: { values[name] = $0 }),
                      prompt: Text(selected?.example?[name] ?? ""))
                .labelsHidden()
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .focused($focusedField, equals: name)
                .onSubmit(primaryAction)
                .padding(.horizontal, 10)
                .frame(width: isCompact ? 116 : 168, height: 32)
                .background(SumlineAppearance.paperField, in: RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small))
                .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small)
                    .strokeBorder(isFocused ? SumlineAppearance.accent : SumlineAppearance.hairline, lineWidth: isFocused ? 2 : 1))
                .accessibilityLabel(name)
                .accessibilityIdentifier("field-\(name)")
        }
    }

    @ViewBuilder
    private func receiptRow(_ row: TemplateReceipt.Row) -> some View {
        switch row.kind {
        case .heading:
            Text(row.label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(SumlineAppearance.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
                .accessibilityAddTraits(.isHeader)
        case .result, .total:
            let isTotal = row.kind == .total
            HStack(spacing: 10) {
                Text(row.label).lineLimit(1)
                Spacer(minLength: 8)
                if isTotal, isComplete {
                    Capsule().fill(Color(nsColor: SumlineAppearance.limeLight)).frame(width: 16, height: 5).accessibilityHidden(true)
                }
                Text(row.value ?? "").lineLimit(1).minimumScaleFactor(0.7)
            }
            .font(Font(SumlineAppearance.editorFont(size: isTotal ? 18 : 15, weight: isTotal ? .semibold : .regular) as CTFont))
            .padding(.top, isTotal ? 6 : 0)
            .accessibilityElement(children: .combine)
        }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Spacer()
            Button { dismiss() } label: { HStack(spacing: 8) { Text("Cancel"); KeyCap(key: "esc") } }
                .buttonStyle(SumlineSecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)
            if selection != nil, fields.isEmpty {
                Button { create() } label: {
                    HStack(spacing: 8) { Text(selected == nil ? "Create Blank Note" : "Use Template"); KeyCap(key: "↩") }
                }
                .buttonStyle(SumlinePrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("chooseTemplate")
            } else if selection != nil {
                Button { create() } label: { HStack(spacing: 8) { Text("Create Note"); KeyCap(key: "↩") } }
                    .buttonStyle(SumlinePrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(isComplete == false)
                    .accessibilityIdentifier("createFromTemplate")
            }
        }
    }

    // MARK: Pieces

    private var dashedRule: some View {
        ReceiptCut()
            .stroke(SumlineAppearance.inkTertiary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    private func rule(vertical: Bool) -> some View {
        Rectangle().fill(SumlineAppearance.hairline)
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
            .accessibilityHidden(true)
    }

    // MARK: Actions

    /// Return: create when nothing is missing, otherwise go to the first empty field.
    private func primaryAction() {
        guard selection != nil else { return }
        if isComplete { return create() }
        focusedField = fields.first { values[$0, default: ""].trimmingCharacters(in: .whitespaces).isEmpty }
    }

    private func create() {
        guard let selection, visible.contains(selection) else { return }
        if selection == Self.blankID {
            onCreate(nil)
        } else {
            guard let selected, let text = TemplateFiller.fill(selected.text, with: values) else { return }
            onCreate(text)
        }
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
                    category = nil
                    selection = saved.id
                    request = ""
                    message = String(localized: "Saved to My Templates.")
                } else {
                    message = String(localized: "Sumline couldn’t turn that into a template.")
                }
            } catch is CancellationError {
            } catch {
                message = error.localizedDescription
            }
        }
    }
}
