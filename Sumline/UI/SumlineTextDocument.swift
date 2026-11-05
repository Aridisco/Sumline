import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Sumline's own format: UTF-8 text, declared in Sumline-Info.plist so Finder opens it with the app.
    static let sumlineNote = UTType(exportedAs: "com.arielefumagalli.sumline.note", conformingTo: .plainText)
    /// Notes from the Numi app (same plain-text syntax); import only, the format is not ours to declare.
    static let numi = UTType(filenameExtension: "numi", conformingTo: .plainText) ?? .plainText
    static let markdownText = UTType(filenameExtension: "md", conformingTo: .plainText) ?? .plainText
}

/// A note ready to write: `.sumline` text, Markdown or PDF, made when the user picks the format.
struct SumlineExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.sumlineNote, .markdownText, .pdf] }
    var data: Data
    var contentType: UTType

    init(data: Data, contentType: UTType) {
        self.data = data
        self.contentType = contentType
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
        contentType = configuration.contentType
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
