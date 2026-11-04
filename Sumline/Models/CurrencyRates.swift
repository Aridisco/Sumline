import Foundation

nonisolated struct CurrencyRates: Codable, Equatable, Sendable {
    /// Units of each currency per 1 EUR (ECB convention); EUR itself is implicit.
    var perEuro: [String: Double]
    /// Reference date published by the source; nil for the built-in table.
    var date: Date?
    var source: String
    /// True when the rates may not reflect today's market (built-in, or the last fetch is old).
    var isStale: Bool

    func euroValue(of code: String) -> Double? {
        if code == "eur" { return 1 }
        // Bulgaria joined the euro in 2026: the lev keeps its fixed conversion rate and the ECB no longer publishes it.
        if code == "bgn" { return 1 / 1.95583 }
        guard let rate = perEuro[code], rate > 0 else { return nil }
        return 1 / rate
    }

    var summary: String {
        guard let date else { return "\(source) rates (approximate, offline)" }
        let day = date.formatted(date: .abbreviated, time: .omitted)
        return isStale ? "\(source) rates from \(day) (offline)" : "\(source) rates, \(day)"
    }

    // Approximate offline fallback, always marked stale. USD/GBP keep the original fixed ratios.
    static let builtIn = CurrencyRates(perEuro: [
        "usd": 1.09, "gbp": 1.09 / 1.27, "jpy": 162, "chf": 0.94, "cad": 1.48, "aud": 1.65, "cny": 7.8,
        "sek": 11.5, "nok": 11.7, "dkk": 7.46, "pln": 4.3, "czk": 25.2, "huf": 395, "inr": 91, "brl": 6.0,
        "mxn": 20, "hkd": 8.5, "sgd": 1.45, "krw": 1_480, "nzd": 1.8, "zar": 20,
        "ron": 5.0, "isk": 145, "try": 48, "ils": 3.9, "idr": 18_800, "myr": 4.9, "php": 66, "thb": 37.5
    ], date: nil, source: "Built-in", isStale: true)
}

extension CurrencyRates {
    /// Parses the ECB daily reference feed (eurofxref-daily.xml): `<Cube time='…'>` + `<Cube currency='USD' rate='1.08'/>`.
    nonisolated static func parseECB(_ xml: String) -> CurrencyRates? {
        guard let time = xml.firstMatch(of: /time=['"](\d{4}-\d{2}-\d{2})['"]/)?.1,
              let date = try? Date(String(time) + "T12:00:00Z", strategy: .iso8601) else { return nil }
        var perEuro: [String: Double] = [:]
        for match in xml.matches(of: /currency=['"]([A-Z]{3})['"]\s+rate=['"]([0-9.]+)['"]/) {
            if let rate = Double(match.2), rate > 0, rate.isFinite { perEuro[match.1.lowercased()] = rate }
        }
        guard perEuro.isEmpty == false else { return nil }
        return CurrencyRates(perEuro: perEuro, date: date, source: "ECB", isStale: false)
    }

    /// ECB publishes on business days, so anything older than four days means the fetch has not succeeded recently.
    nonisolated func marked(asOf now: Date) -> CurrencyRates {
        var rates = self
        rates.isStale = date.map { now.timeIntervalSince($0) > 4 * 86_400 } ?? true
        return rates
    }
}
