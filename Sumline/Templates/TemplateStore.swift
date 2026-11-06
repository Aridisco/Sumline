import Foundation
import Observation

@MainActor
@Observable
final class TemplateStore {
    @ObservationIgnored private let fileURL: URL
    let builtIns: [SumlineTemplate]
    private(set) var userTemplates: [SumlineTemplate]
    var saveError: String?

    nonisolated static var defaultFileURL: URL {
        URL.applicationSupportDirectory.appending(path: "Sumline/templates.json")
    }

    init(fileURL: URL = TemplateStore.defaultFileURL, bundle: Bundle = .main) {
        self.fileURL = fileURL
        builtIns = Self.builtIns(in: bundle)
        var loadError: String?
        userTemplates = Self.load(from: fileURL, loadError: &loadError)
        saveError = loadError
    }

    var all: [SumlineTemplate] { builtIns + userTemplates }

    @discardableResult
    func add(title: String, summary: String = "", text: String, example: [String: String]? = nil) -> SumlineTemplate {
        let clean = title.components(separatedBy: .newlines).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let template = SumlineTemplate(id: UUID().uuidString, title: clean.isEmpty ? "Untitled Template" : clean,
                                       summary: summary, category: .mine, text: text, example: example)
        userTemplates.append(template)
        save()
        return template
    }

    func delete(_ id: String) {
        userTemplates.removeAll { $0.id == id }
        save()
    }

    nonisolated static func builtIns(in bundle: Bundle) -> [SumlineTemplate] {
        guard let url = bundle.url(forResource: "BuiltInTemplates", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let templates = try? JSONDecoder().decode([SumlineTemplate].self, from: data) else { return [] }
        return templates
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(userTemplates).write(to: fileURL, options: .atomic)
            saveError = nil
        } catch {
            saveError = "Templates could not be saved: \(error.localizedDescription)"
        }
    }

    private static func load(from fileURL: URL, loadError: inout String?) -> [SumlineTemplate] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        do {
            return try JSONDecoder().decode([SumlineTemplate].self, from: data)
        } catch {
            // Like notes.json: an unreadable file is moved aside, never overwritten by the next save.
            let backup = fileURL.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: fileURL, to: backup)
            loadError = "The templates file could not be read and was moved to \(backup.lastPathComponent)."
            return []
        }
    }
}
