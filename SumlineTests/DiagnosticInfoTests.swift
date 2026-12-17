import Foundation
import Testing
@testable import Sumline

@MainActor
struct DiagnosticInfoTests {
    private let rates = CurrencyRates(perEuro: ["usd": 1.1], date: Date(timeIntervalSince1970: 1_765_800_000),
                                      source: "ECB", isStale: false)

    @Test("Diagnostic info lists versions, Apple Intelligence, rates and the note count, one per line")
    func lines() {
        let info = DiagnosticInfo(appVersion: "1.2", build: "34", macOSVersion: "27.0.1",
                                  ai: .unavailable("Apple Intelligence is turned off."), rates: rates, noteCount: 3)
        #expect(info.text == """
            Sumline 1.2 (34)
            macOS 27.0.1
            Apple Intelligence: Apple Intelligence is turned off.
            Exchange rates: \(rates.summary)
            Notes: 3
            """)
        var available = info
        available.ai = .available
        #expect(available.text.contains("Apple Intelligence: available"))
    }

    @Test("Diagnostic info never carries a note's title, text or tags")
    func noNoteContent() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("diagnostics-\(UUID().uuidString).json")
        let store = NoteStore(fileURL: file)
        store.importText("secret_rent = 1234 EUR", named: "Private budget")
        store.applyMetadata(.init(title: "Private budget", summary: "", tags: ["confidential"]))
        let text = DiagnosticInfo.current(noteCount: store.notes.count, rates: rates, ai: .available).text
        #expect(text.contains("Notes: \(store.notes.count)"))
        for secret in ["secret_rent", "1234", "Private budget", "confidential"] {
            #expect(text.contains(secret) == false, "\(secret) leaked into the diagnostic info")
        }
    }
}
