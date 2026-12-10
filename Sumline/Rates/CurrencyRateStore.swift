import Foundation
import Observation

/// ECB fiat rates plus CoinGecko crypto prices, merged into `current` so every conversion goes through EUR.
@MainActor
@Observable
final class CurrencyRateStore {
    private(set) var current: CurrencyRates
    private(set) var isUpdatingECB = false
    private(set) var ecbUpdateFailed = false
    @ObservationIgnored private var fiat: CurrencyRates
    @ObservationIgnored private var crypto: CurrencyRates?
    @ObservationIgnored private let cacheURL: URL
    @ObservationIgnored private let cryptoCacheURL: URL
    @ObservationIgnored private var fetchedAt: Date?
    @ObservationIgnored private var cryptoRequestedAt: Date?
    @ObservationIgnored private let fetch: @Sendable (URLRequest) async throws -> (Data, URLResponse)

    private struct Cache: Codable {
        var rates: CurrencyRates
        var fetchedAt: Date
    }

    nonisolated static let feedURL = URL(string: "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml")!
    nonisolated static let cryptoURL: URL = {
        var components = URLComponents(string: "https://api.coingecko.com/api/v3/simple/price")!
        components.queryItems = [URLQueryItem(name: "ids", value: CurrencyRates.cryptoIDs.values.sorted().joined(separator: ",")),
                                 URLQueryItem(name: "vs_currencies", value: "eur")]
        return components.url!
    }()

    init(cacheURL: URL = URL.applicationSupportDirectory.appending(path: "Sumline/rates.json"),
         cryptoCacheURL: URL = URL.applicationSupportDirectory.appending(path: "Sumline/crypto.json"),
         fetch: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(for: $0) }) {
        self.cacheURL = cacheURL
        self.cryptoCacheURL = cryptoCacheURL
        self.fetch = fetch
        let cache = (try? Data(contentsOf: cacheURL)).flatMap { try? JSONDecoder().decode(Cache.self, from: $0) }
        fetchedAt = cache?.fetchedAt
        fiat = cache?.rates ?? .builtIn
        crypto = (try? Data(contentsOf: cryptoCacheURL)).flatMap { try? JSONDecoder().decode(CurrencyRates.self, from: $0) }
        current = fiat.marked(asOf: .now).merged(with: crypto, asOf: .now)
    }

    /// Fetches at most every 6 hours; on failure keeps the last rates and only re-evaluates their staleness.
    func refreshIfNeeded(now: Date = .now) async {
        guard !isUpdatingECB else { return }
        if let fetchedAt, now.timeIntervalSince(fetchedAt) < 6 * 3_600 {
            current = fiat.marked(asOf: now).merged(with: crypto, asOf: now)
            return
        }
        _ = await updateECB(now: now)
    }

    func refreshECBNow(now: Date = .now) async {
        guard !isUpdatingECB else { return }
        ecbUpdateFailed = false
        ecbUpdateFailed = !(await updateECB(now: now))
    }

    private func updateECB(now: Date) async -> Bool {
        isUpdatingECB = true
        defer {
            current = fiat.marked(asOf: now).merged(with: crypto, asOf: now)
            isUpdatingECB = false
        }
        guard let (data, response) = try? await fetch(URLRequest(url: Self.feedURL, timeoutInterval: 10)),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let rates = CurrencyRates.parseECB(String(decoding: data, as: UTF8.self)) else { return false }
        fetchedAt = now
        fiat = rates
        ecbUpdateFailed = false
        Self.write(Cache(rates: rates, fetchedAt: now), to: cacheURL)
        return true
    }

    /// Called when a note uses a crypto unit. At most one request every 5 minutes (CoinGecko's free tier is rate limited);
    /// on failure the last prices stay, marked `≈` after an hour and dropped after a day, so a price is never made up.
    func refreshCryptoIfNeeded(now: Date = .now) async {
        // UI tests stay offline so results are deterministic.
        guard ProcessInfo.processInfo.environment["SUMLINE_UI_TESTING"] != "1" else { return }
        if let cryptoRequestedAt, now.timeIntervalSince(cryptoRequestedAt) < 5 * 60 { return }
        cryptoRequestedAt = now
        defer { current = fiat.marked(asOf: now).merged(with: crypto, asOf: now) }
        guard let (data, response) = try? await fetch(URLRequest(url: Self.cryptoURL, timeoutInterval: 10)),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let prices = CurrencyRates.parseCoinGecko(data, at: now) else { return }
        crypto = prices
        Self.write(prices, to: cryptoCacheURL)
    }

    private static func write(_ value: some Encodable, to url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(value).write(to: url, options: .atomic)
    }
}
