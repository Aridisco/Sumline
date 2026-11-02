import Foundation
import Observation

@MainActor
@Observable
final class CurrencyRateStore {
    private(set) var current: CurrencyRates
    @ObservationIgnored private let cacheURL: URL
    @ObservationIgnored private var fetchedAt: Date?

    private struct Cache: Codable {
        var rates: CurrencyRates
        var fetchedAt: Date
    }

    nonisolated static let feedURL = URL(string: "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml")!

    init(cacheURL: URL = URL.applicationSupportDirectory.appending(path: "Sumline/rates.json")) {
        self.cacheURL = cacheURL
        let cache = (try? Data(contentsOf: cacheURL)).flatMap { try? JSONDecoder().decode(Cache.self, from: $0) }
        fetchedAt = cache?.fetchedAt
        current = cache?.rates.marked(asOf: .now) ?? .builtIn
    }

    /// Fetches at most every 6 hours; on failure keeps the last rates and only re-evaluates their staleness.
    func refreshIfNeeded(now: Date = .now) async {
        if let fetchedAt, now.timeIntervalSince(fetchedAt) < 6 * 3_600 { return }
        do {
            let (data, response) = try await URLSession.shared.data(for: URLRequest(url: Self.feedURL, timeoutInterval: 10))
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  let rates = CurrencyRates.parseECB(String(decoding: data, as: UTF8.self)) else {
                current = current.marked(asOf: now)
                return
            }
            fetchedAt = now
            current = rates.marked(asOf: now)
            try? FileManager.default.createDirectory(at: cacheURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? JSONEncoder().encode(Cache(rates: rates, fetchedAt: now)).write(to: cacheURL, options: .atomic)
        } catch {
            current = current.marked(asOf: now)
        }
    }
}
