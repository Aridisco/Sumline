import AppKit

/// A note as Markdown, or laid out on paper for PDF and printing. Results come from the engine, as on screen.
enum NoteExport {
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

    /// A print job saved to a file, so long notes break into pages (`pdfOperation` makes one tall page).
    @MainActor static func pdf(lines: [CalculationLine], precision: Int) -> Data {
        let file = URL.temporaryDirectory.appending(path: "Sumline-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: file) }
        let info = printInfo
        info.jobDisposition = .save
        info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = file
        let operation = NSPrintOperation(view: paperView(lines: lines, precision: precision), printInfo: info)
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
