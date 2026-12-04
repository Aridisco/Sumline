import Foundation

nonisolated enum TimeZoneResolver {
    // Common cities that are not IANA identifiers of their own.
    private static let aliases = [
        "milan": "Europe/Rome", "florence": "Europe/Rome", "naples": "Europe/Rome", "munich": "Europe/Berlin",
        "san francisco": "America/Los_Angeles", "sf": "America/Los_Angeles", "seattle": "America/Los_Angeles",
        "boston": "America/New_York", "washington": "America/New_York", "miami": "America/New_York",
        "beijing": "Asia/Shanghai", "mumbai": "Asia/Kolkata", "delhi": "Asia/Kolkata", "osaka": "Asia/Tokyo"
    ]

    /// Accepts an abbreviation (HKT, PST, UTC), an IANA identifier (Europe/Berlin) or a city name (Berlin, New York).
    static func zone(named raw: String) -> TimeZone? {
        let name = raw.trimmingCharacters(in: .whitespaces)
        guard name.isEmpty == false else { return nil }
        if name.count <= 5, name.allSatisfy(\.isLetter), let zone = TimeZone(abbreviation: name.uppercased()) { return zone }
        if let alias = aliases[name.lowercased()] { return TimeZone(identifier: alias) }
        if name.contains("/") {
            // The engine lowercases the line first, so `Europe/Rome` arrives as `europe/rome`.
            return TimeZone(identifier: name) ?? TimeZone.knownTimeZoneIdentifiers
                .first { $0.caseInsensitiveCompare(name) == .orderedSame }
                .flatMap(TimeZone.init(identifier:))
        }
        let key = name.lowercased().replacingOccurrences(of: " ", with: "_")
        return TimeZone.knownTimeZoneIdentifiers
            .first { $0.split(separator: "/").last?.lowercased() == key }
            .flatMap(TimeZone.init(identifier:))
    }

    static func label(for zone: TimeZone) -> String {
        guard let city = zone.identifier.split(separator: "/").last, zone.identifier.contains("/") else { return zone.identifier }
        return city.replacingOccurrences(of: "_", with: " ")
    }
}
