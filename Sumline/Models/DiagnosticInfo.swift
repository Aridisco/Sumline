import Foundation

/// The text that Settings › Copy Diagnostic Info puts on the clipboard, for bug reports.
/// It holds versions, states and a count only: never a note's text, title or tags.
nonisolated struct DiagnosticInfo: Equatable, Sendable {
    var appVersion: String
    var build: String
    var macOSVersion: String
    var ai: SumlineAIAvailability
    var rates: CurrencyRates
    var noteCount: Int

    /// English on purpose: it is read by whoever handles the report, whatever the Mac's language.
    var text: String {
        [
            "Sumline \(appVersion) (\(build))",
            "macOS \(macOSVersion)",
            "Apple Intelligence: \(ai.message ?? "available")",
            "Exchange rates: \(rates.summary)",
            "Notes: \(noteCount)",
        ].joined(separator: "\n")
    }
}

extension DiagnosticInfo {
    /// This Mac and this copy of Sumline, now.
    static func current(noteCount: Int, rates: CurrencyRates, ai: SumlineAIAvailability) -> DiagnosticInfo {
        let info = Bundle.main.infoDictionary
        let os = ProcessInfo.processInfo.operatingSystemVersion
        return DiagnosticInfo(appVersion: info?["CFBundleShortVersionString"] as? String ?? "unknown",
                              build: info?["CFBundleVersion"] as? String ?? "unknown",
                              macOSVersion: "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)",
                              ai: ai, rates: rates, noteCount: noteCount)
    }
}
