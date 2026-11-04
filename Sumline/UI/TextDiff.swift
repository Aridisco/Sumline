import Foundation

/// Which characters of a new text differ from an old one: what the SumTools preview tints green and the wave animates.
nonisolated enum TextDiff {
    /// Changed zones of `new`, as UTF-16 ranges (the text view's units), sorted and merged.
    /// Lines are matched first; a changed line paired with an old one keeps only its added characters,
    /// an unpaired one is changed whole. Zones under 3 visible characters grow to their whole word.
    static func changedRanges(from old: String, to new: String) -> [NSRange] {
        let oldLines = old.components(separatedBy: "\n")
        let newLines = new.components(separatedBy: "\n")
        var removed = Set<Int>(), inserted = Set<Int>()
        for change in newLines.difference(from: oldLines) {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var lineStarts: [Int] = []
        var offset = 0
        for line in newLines {
            lineStarts.append(offset)
            offset += line.utf16.count + 1
        }
        var ranges: [NSRange] = []
        var i = 0, j = 0
        while i < oldLines.count || j < newLines.count {
            var gone: [Int] = [], added: [Int] = []
            while removed.contains(i) { gone.append(i); i += 1 }
            while inserted.contains(j) { added.append(j); j += 1 }
            if gone.isEmpty, added.isEmpty { i += 1; j += 1; continue }
            for (k, line) in added.enumerated() {
                let characters = Array(newLines[line])
                let zones = k < gone.count ? addedZones(from: Array(oldLines[gone[k]]), to: characters) : [0..<characters.count]
                let utf16 = utf16Offsets(of: characters)
                for zone in zones {
                    guard let word = widened(trimmed(zone, in: characters), in: characters) else { continue }
                    ranges.append(NSRange(location: lineStarts[line] + utf16[word.lowerBound], length: utf16[word.upperBound] - utf16[word.lowerBound]))
                }
            }
        }
        return merged(ranges)
    }

    /// Runs of characters `new` adds to `old`, as character indices.
    private static func addedZones(from old: [Character], to new: [Character]) -> [Range<Int>] {
        var indices: [Int] = []
        for change in new.difference(from: old) {
            if case .insert(let offset, _, _) = change { indices.append(offset) }
        }
        var zones: [Range<Int>] = []
        for index in indices.sorted() {
            if let last = zones.last, last.upperBound == index {
                zones[zones.count - 1] = last.lowerBound..<(index + 1)
            } else {
                zones.append(index..<(index + 1))
            }
        }
        return zones
    }

    private static func trimmed(_ zone: Range<Int>, in characters: [Character]) -> Range<Int> {
        var lower = zone.lowerBound, upper = zone.upperBound
        while lower < upper, characters[lower].isWhitespace { lower += 1 }
        while upper > lower, characters[upper - 1].isWhitespace { upper -= 1 }
        return lower..<upper
    }

    /// Nil for a zone with nothing visible; a zone under 3 characters grows to the surrounding non-space run.
    private static func widened(_ zone: Range<Int>, in characters: [Character]) -> Range<Int>? {
        guard zone.isEmpty == false else { return nil }
        guard zone.count < 3 else { return zone }
        var lower = zone.lowerBound, upper = zone.upperBound
        while lower > 0, characters[lower - 1].isWhitespace == false { lower -= 1 }
        while upper < characters.count, characters[upper].isWhitespace == false { upper += 1 }
        return lower..<upper
    }

    /// UTF-16 offset of each character index, plus one past the end.
    private static func utf16Offsets(of characters: [Character]) -> [Int] {
        var offsets = [0]
        for character in characters { offsets.append(offsets[offsets.count - 1] + character.utf16.count) }
        return offsets
    }

    private static func merged(_ ranges: [NSRange]) -> [NSRange] {
        var result: [NSRange] = []
        for range in ranges.sorted(by: { $0.location < $1.location }) {
            if let last = result.last, range.location <= NSMaxRange(last) {
                result[result.count - 1] = NSUnionRange(last, range)
            } else {
                result.append(range)
            }
        }
        return result
    }
}
