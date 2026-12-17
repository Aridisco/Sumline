import Foundation

/// The facts "Copy Diagnostic Info" puts on the pasteboard. It only holds counts, versions and dates:
/// there is no field for note text or titles, so none can leak into a bug report.
nonisolated struct DiagnosticInfo: Equatable, Sendable {
    var appVersion: String
    var build: String
    var macOSVersion: String
    var aiStatus: String
    var ratesSource: String
    var ratesDate: Date?
    var ratesAreStale: Bool
    var cryptoDate: Date?
    var noteCount: Int

    /// Plain English, one `Label: value` per line, the same on every Mac so a report is easy to read.
    func report(now: Date = .now) -> String {
        var lines = [
            "Sumline \(appVersion) (\(build))",
            "macOS: \(macOSVersion)",
            "Apple Intelligence: \(aiStatus)",
            "Exchange rates: \(ratesLine(now: now))",
            "Notes: \(noteCount)",
        ]
        if let cryptoDate { lines.insert("Crypto prices: \(Self.age(of: cryptoDate, now: now))", at: 4) }
        return lines.joined(separator: "\n")
    }

    private func ratesLine(now: Date) -> String {
        guard let ratesDate else { return "\(ratesSource), approximate" }
        return "\(ratesSource), \(Self.age(of: ratesDate, now: now))" + (ratesAreStale ? ", stale" : "")
    }

    private static func age(of date: Date, now: Date) -> String {
        let day = date.formatted(.iso8601.year().month().day())
        let days = Calendar(identifier: .gregorian).dateComponents([.day], from: date, to: now).day ?? 0
        return days > 0 ? "\(day) (\(days) \(days == 1 ? "day" : "days") old)" : day
    }
}

extension DiagnosticInfo {
    /// Reads the running app. `noteCount` is a count, never the notes themselves.
    static func current(rates: CurrencyRates, noteCount: Int, ai: SumlineAIAvailability, bundle: Bundle = .main) -> DiagnosticInfo {
        DiagnosticInfo(
            appVersion: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            build: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown",
            macOSVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            aiStatus: ai.message.map { "unavailable (\($0))" } ?? "available",
            ratesSource: rates.source,
            ratesDate: rates.date,
            ratesAreStale: rates.isStale,
            cryptoDate: rates.cryptoDate,
            noteCount: noteCount)
    }
}
