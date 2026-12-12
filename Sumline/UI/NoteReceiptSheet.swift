import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// The R07 note receipt, shared by both PDF export entry points.
struct NoteReceiptSheet: View {
    let receipt: NoteReceipt
    @AppStorage(SumlineSettings.fontSizeKey) private var fontSize = SumlineSettings.defaultFontSize
    @Environment(\.dismiss) private var dismiss
    @State private var pdf: SumlineExportFile?
    @State private var exportError: String?

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ReceiptPaper(receipt: receipt, fontSize: fontSize)
                .clipShape(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small))
                .overlay(RoundedRectangle(cornerRadius: SumlineAppearance.Radius.small)
                    .strokeBorder(SumlineAppearance.hairline))
            VStack(alignment: .leading, spacing: 8) {
                Button("Copy as text") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(receipt.plainText, forType: .string)
                }
                .buttonStyle(SumlinePrimaryButtonStyle())
                Button("Export PDF", action: preparePDF)
                    .buttonStyle(SumlineSecondaryButtonStyle())
                Button { dismiss() } label: {
                    HStack(spacing: 8) { Text("Close"); KeyCap(key: "esc") }
                }
                .buttonStyle(SumlineSecondaryButtonStyle())
                .keyboardShortcut(.cancelAction)
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(20)
        .background(SumlineAppearance.sidebar)
        .onExitCommand { dismiss() }
        .fileExporter(
            isPresented: Binding(get: { pdf != nil }, set: { if $0 == false { pdf = nil } }),
            document: pdf, contentType: .pdf, defaultFilename: receipt.title
        ) { result in
            if case let .failure(error) = result { exportError = error.localizedDescription }
        }
        .alert("File", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
        } message: { Text(exportError ?? "") }
    }

    private func preparePDF() {
        let data = NoteExport.pdf(receipt: receipt, fontSize: fontSize)
        guard data.isEmpty == false else {
            exportError = String(localized: "Couldn’t create the PDF.")
            return
        }
        pdf = SumlineExportFile(data: data, contentType: .pdf)
    }
}

private struct ReceiptPaper: NSViewRepresentable {
    let receipt: NoteReceipt
    let fontSize: CGFloat

    final class Coordinator {
        var fontSize: CGFloat?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.appearance = NSAppearance(named: .aqua)
        scroll.backgroundColor = SumlineAppearance.paperColor
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        updateNSView(scroll, context: context)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard context.coordinator.fontSize != fontSize else { return }
        context.coordinator.fontSize = fontSize
        let view = NoteExport.receiptView(receipt, fontSize: fontSize)
        view.setAccessibilityLabel(String(localized: "Note receipt"))
        view.setAccessibilityIdentifier("noteReceipt")
        scroll.documentView = view
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSScrollView, context: Context) -> CGSize? {
        guard let paper = nsView.documentView else { return nil }
        return CGSize(width: NoteExport.receiptWidth, height: min(440, paper.frame.height))
    }
}
