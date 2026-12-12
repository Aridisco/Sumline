import Foundation
import Testing
@testable import Sumline

struct TextWaveTests {
    @Test("The saved terracotta preference still chooses Lime")
    func savedEffectCompatibility() {
        #expect(TextWaveTiming.Effect.saved("terracotta") == .lime)
        #expect(TextWaveTiming.Effect.saved("off") == .off)
        #expect(TextWaveTiming.Effect.saved(nil) == .lime)
    }

    private func changed(_ old: String, _ new: String) -> [String] {
        TextDiff.changedRanges(from: old, to: new).map { (new as NSString).substring(with: $0) }
    }

    @Test("Only what a line adds is changed")
    func addedAtEnd() {
        #expect(changed("fuel = 450 km * 0.08 EUR", "fuel = 450 km * 0.08 EUR/km") == ["/km"])
    }

    @Test("A tiny change grows to its whole word")
    func widensToWord() {
        #expect(changed("per person = 90 EUR / 3", "per_person = 90 EUR / 3") == ["per_person"])
    }

    @Test("A new line is changed whole, without its outer spaces")
    func newLine() {
        #expect(changed("a = 1", "a = 1\n  total = a * 2 ") == ["total = a * 2"])
    }

    @Test("A deleted line changes nothing that is left")
    func deletedLine() {
        #expect(changed("a = 1\nb = 2\nc = 3", "a = 1\nc = 3").isEmpty)
    }

    @Test("A moved line is changed where it lands")
    func movedLine() {
        let new = "c = 3\na = 1\nb = 2"
        #expect(TextDiff.changedRanges(from: "a = 1\nb = 2\nc = 3", to: new) == [NSRange(location: 0, length: 5)])
    }

    @Test("Offsets are UTF-16, emoji count as one letter")
    func emoji() {
        let new = "🚗 fuel = 40 EUR\n🏨 hotel = 90 EUR/night"
        let ranges = TextDiff.changedRanges(from: "🚗 fuel = 40 EUR\n🏨 hotel = 90 EUR", to: new)
        #expect(ranges.map { (new as NSString).substring(with: $0) } == ["/night"])
        #expect(ranges.first?.location == ("🚗 fuel = 40 EUR\n🏨 hotel = 90 EUR" as NSString).length)
    }

    @Test("A long line that wraps is still diffed by characters")
    func longLine() {
        let base = String(repeating: "price + ", count: 30) + "tax"
        #expect(changed(base, base + " in EUR") == ["in EUR"])
    }

    @Test("The same text has no changes")
    func unchanged() {
        #expect(changed("a = 1\nb = 2", "a = 1\nb = 2").isEmpty)
        #expect(changed("", "").isEmpty)
    }

    @Test("Wave phases run 0 to 1 along the diagonal")
    func phases() {
        let points = [CGPoint(x: 10, y: 10), CGPoint(x: 60, y: 10), CGPoint(x: 10, y: 40), CGPoint(x: 110, y: 40)]
        let phases = TextWaveTiming.phases(of: points)
        #expect(phases.first == 0)
        #expect(phases.last == 1)
        #expect(phases.allSatisfy { (0...1).contains($0) })
        #expect(phases[1] > phases[2], "across the row counts more than down the lines")
    }

    @Test("One letter starts at once, without dividing by zero")
    func singleLetter() {
        #expect(TextWaveTiming.phases(of: [CGPoint(x: 5, y: 5)]) == [0])
        #expect(TextWaveTiming.sweep(.medium, letters: 1) == 0)
        #expect(TextWaveTiming.sweep(.medium, letters: 3) < TextWaveTiming.Speed.medium.sweep)
        #expect(TextWaveTiming.sweep(.slow, letters: 500) == TextWaveTiming.Speed.slow.sweep)
    }
}
