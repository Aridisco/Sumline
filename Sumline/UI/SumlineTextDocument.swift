import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Sumline's own format: UTF-8 text, declared in Sumline-Info.plist so Finder opens it with the app.
    static let sumlineNote = UTType(exportedAs: "com.arielefumagalli.sumline.note", conformingTo: .plainText)
    /// Notes from the Numi app (same plain-text syntax); import only, the format is not ours to declare.
    static let numi = UTType(filenameExtension: "numi", conformingTo: .plainText) ?? .plainText
}

struct SumlineTextDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.sumlineNote, .numi, .plainText] }
    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
