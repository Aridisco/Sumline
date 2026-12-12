import AppKit

/// A note as Markdown, or laid out on paper for PDF and printing. Results come from the engine, as on screen.
enum NoteExport {
    static let receiptWidth: CGFloat = 344
    /// `#` headings stay headings; the lines under each become an Expression | Result table.
    nonisolated static func markdown(lines: [CalculationLine], precision: Int) -> String {
        var output: [String] = []
        var inTable = false
        for line in lines {
            let trimmed = line.source.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                inTable = false
                if output.last?.isEmpty == false { output.append("") }
            } else if let heading = heading(trimmed) {
                inTable = false
                if output.isEmpty == false, output.last?.isEmpty == false { output.append("") }
                output.append(heading)
            } else {
                if inTable == false {
                    output += ["| Expression | Result |", "|---|---|"]
                    inTable = true
                }
                let result = line.formattedResult(precision: precision) ?? ""
                output.append("| `\(cell(trimmed))` | \(cell(result)) |")
            }
        }
        while output.last?.isEmpty == true { output.removeLast() }
        return output.joined(separator: "\n") + "\n"
    }

    /// `#Food` → `# Food`; nil when the line isn't a heading.
    nonisolated private static func heading(_ line: String) -> String? {
        guard line.hasPrefix("#") else { return nil }
        let level = min(6, line.prefix { $0 == "#" }.count)
        let title = line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)
        return String(repeating: "#", count: level) + " " + title
    }

    nonisolated private static func cell(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
    }

    /// Black on white whatever the app's appearance: each line, then its result at the right margin.
    @MainActor static func paperView(lines: [CalculationLine], precision: Int) -> NSTextView {
        let width: CGFloat = 468 // US Letter / A4 minus one-inch margins
        let style = NSMutableParagraphStyle()
        style.tabStops = [NSTextTab(textAlignment: .right, location: width - 10)]
        style.paragraphSpacing = 3
        let text = NSMutableAttributedString()
        for line in lines {
            let heading = heading(line.source.trimmingCharacters(in: .whitespaces))
            let font = heading == nil ? NSFont.systemFont(ofSize: 11) : NSFont.boldSystemFont(ofSize: 14)
            var string = heading.map { String($0.drop { $0 == "#" }.dropFirst()) } ?? line.source
            if let result = line.formattedResult(precision: precision) { string += "\t" + result }
            text.append(NSAttributedString(string: string + "\n", attributes: [.font: font, .paragraphStyle: style, .foregroundColor: NSColor.black]))
        }
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: 1))
        view.backgroundColor = .white
        view.isVerticallyResizable = true
        view.textStorage?.setAttributedString(text)
        view.sizeToFit()
        return view
    }

    /// The same paper view used by the preview and the paginated PDF.
    @MainActor static func receiptView(_ receipt: NoteReceipt, fontSize: CGFloat) -> NSTextView {
        let inset: CGFloat = 20
        let columnWidth = receiptWidth - 2 * inset
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: receiptWidth, height: 1))
        view.appearance = NSAppearance(named: .aqua)
        view.backgroundColor = SumlineAppearance.paperColor
        view.isEditable = false
        view.isVerticallyResizable = true
        view.textContainerInset = NSSize(width: inset, height: inset)
        view.textContainer?.lineFragmentPadding = 0

        let body = NSMutableParagraphStyle()
        body.tabStops = [NSTextTab(textAlignment: .right, location: columnWidth)]
        body.paragraphSpacing = 4
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        centered.paragraphSpacing = 4
        let text = NSMutableAttributedString()
        let size = max(13, fontSize - 2)

        func append(_ string: String, size: CGFloat, weight: SumlineAppearance.Weight = .regular,
                    color: NSColor? = nil, style: NSParagraphStyle) {
            text.append(NSAttributedString(string: string + "\n", attributes: [
                .font: SumlineAppearance.editorFont(size: size, weight: weight),
                .foregroundColor: color ?? SumlineAppearance.inkColor,
                .paragraphStyle: style,
            ]))
        }

        if let mark = NSImage(named: "MenuBarSymbol") {
            text.append(receiptAttachment(mark, width: 18, height: 18, style: centered))
        }
        append(receipt.title, size: size + 2, weight: .semibold, style: centered)
        append(receipt.date, size: size - 1, color: SumlineAppearance.inkSecondaryColor, style: centered)
        let cut = NSImage(size: NSSize(width: columnWidth, height: 12), flipped: false) { rect in
            SumlineAppearance.inkSecondaryColor.setStroke()
            let line = NSBezierPath()
            line.setLineDash([2, 2], count: 2, phase: 0)
            line.move(to: NSPoint(x: rect.minX, y: rect.midY))
            line.line(to: NSPoint(x: rect.maxX, y: rect.midY))
            line.stroke()
            return true
        }
        text.append(receiptAttachment(cut, width: columnWidth, height: 12, style: centered))
        if receipt.rows.isEmpty && receipt.summary.isEmpty {
            append(receipt.emptyMessage, size: size, color: SumlineAppearance.inkSecondaryColor, style: centered)
        }
        for row in receipt.rows { append("\(row.label)\t\(row.value)", size: size, style: body) }
        if receipt.rows.isEmpty == false && receipt.summary.isEmpty == false {
            text.append(receiptAttachment(cut, width: columnWidth, height: 12, style: centered))
        }
        for (index, row) in receipt.summary.enumerated() {
            append("\(row.label)\t\(row.value)", size: size, weight: index == 0 ? .semibold : .regular, style: body)
        }
        text.append(receiptAttachment(cut, width: columnWidth, height: 12, style: centered))
        append(receipt.credit, size: size - 2, color: SumlineAppearance.inkSecondaryColor, style: centered)
        view.textStorage?.setAttributedString(text)
        view.sizeToFit()
        return view
    }

    @MainActor private static func receiptAttachment(
        _ image: NSImage, width: CGFloat, height: CGFloat, style: NSParagraphStyle
    ) -> NSAttributedString {
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let line = NSMutableAttributedString(attributedString: NSAttributedString(attachment: attachment))
        line.append(NSAttributedString(string: "\n"))
        line.addAttribute(.paragraphStyle, value: style, range: NSRange(location: 0, length: line.length))
        return line
    }

    /// A print job saved to a file, so long receipts break into pages.
    @MainActor static func pdf(receipt: NoteReceipt, fontSize: CGFloat) -> Data {
        let file = URL.temporaryDirectory.appending(path: "Sumline-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: file) }
        let info = printInfo
        info.jobDisposition = .save
        info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = file
        info.isHorizontallyCentered = true
        let operation = NSPrintOperation(view: receiptView(receipt, fontSize: fontSize), printInfo: info)
        operation.showsPrintPanel = false
        operation.showsProgressPanel = false
        operation.run()
        return (try? Data(contentsOf: file)) ?? Data()
    }

    @MainActor static func print(lines: [CalculationLine], precision: Int, title: String) {
        let operation = NSPrintOperation(view: paperView(lines: lines, precision: precision), printInfo: printInfo)
        operation.jobTitle = title
        operation.run()
    }

    @MainActor private static var printInfo: NSPrintInfo {
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        info.isVerticallyCentered = false
        return info
    }
}
