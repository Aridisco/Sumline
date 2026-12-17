import Foundation
import Testing
@testable import Sumline

struct DiagnosticInfoTests {
    private static let now = Date(timeIntervalSince1970: 1_797_000_000)

    private static func info(date: Date? = now.addingTimeInterval(-3 * 86_400)) -> DiagnosticInfo {
        DiagnosticInfo(appVersion: "1.0", build: "7", macOSVersion: "Version 27.0 (Build 27A1)",
                       aiStatus: "unavailable (This Mac does not support Apple Intelligence.)",
                       ratesSource: "ECB", ratesDate: date, ratesAreStale: false, cryptoDate: nil, noteCount: 12)
    }

    @Test("The report names every field")
    func fieldsPresent() {
        let report = Self.info().report(now: Self.now)
        #expect(report.contains("Sumline 1.0 (7)"))
        #expect(report.contains("macOS: Version 27.0 (Build 27A1)"))
        #expect(report.contains("Apple Intelligence: unavailable"))
        #expect(report.contains("Exchange rates: ECB, 2026-12-"))
        #expect(report.contains("3 days old"))
        #expect(report.contains("Notes: 12"))
    }

    @Test("Offline rates and crypto prices are described")
    func offlineAndCrypto() {
        var value = Self.info(date: nil)
        value.cryptoDate = Self.now
        let report = value.report(now: Self.now)
        #expect(report.contains("Exchange rates: ECB, approximate"))
        #expect(report.contains("Crypto prices: 2026-"))
    }

    @Test("Note text and titles never reach the report")
    func noNoteContent() {
        let note = Note(id: UUID(), title: "Secret Salary Plan", text: "salary = 4200 EUR\nbonus = 10% of salary", createdAt: .now, modifiedAt: .now)
        let store = [note]
        let report = DiagnosticInfo.current(rates: .builtIn, noteCount: store.count, ai: .available).report()
        for secret in [note.title, "salary", "4200", "bonus"] { #expect(report.contains(secret) == false) }
        #expect(report.contains("Notes: 1"))
    }
}
