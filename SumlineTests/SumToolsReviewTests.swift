import Foundation
import Testing
@testable import Sumline

struct SumToolsReviewTests {
    private let before = """
    # Car costs
    fuel = 450 km * 0.08 EUR/km +
    insurance = 540 EUR
    per km = 900 EUR / 14000
    """
    private let after = """
    # Car costs
    fuel = 450 km * 0.08 EUR/km
    insurance = 540 EUR
    tax = 210 EUR
    per km = 900 EUR / 14000
    total
    """

    @Test("Each removed line sits just above the line that replaces it; new lines count as added")
    func rows() {
        let review = SumToolsReview(from: before, to: after)
        #expect(review.rows.map(\.kind) == [.same, .removed, .added, .same, .added, .same, .added])
        #expect(review.rows[1].line == 1 && review.rows[2].line == 1)
        #expect(review.rows.last?.line == 5)
        #expect((review.fixed, review.added, review.removed) == (1, 2, 0))
        #expect(review.changes == 3)
        #expect(review.text.components(separatedBy: "\n").count == review.rows.count)
    }

    @Test("Removed rows keep their old result and every row gets its own id")
    func results() {
        let engine = CalculatorEngine()
        let review = SumToolsReview(from: before, to: after)
        let lines = review.lines(old: engine.evaluate(document: before), new: engine.evaluate(document: after))
        #expect(lines.map(\.id) == Array(review.rows.indices))
        #expect(lines[1].message != nil)
        #expect(lines[2].result != nil)
    }

    @Test("A line removed with nothing in its place counts as removed")
    func removal() {
        let review = SumToolsReview(from: "a = 1\nb = 2\nc = 3", to: "a = 1\nc = 3")
        #expect(review.rows.map(\.kind) == [.same, .removed, .same])
        #expect((review.fixed, review.added, review.removed) == (0, 0, 1))
    }

    @Test("The total is the last total line, else the line the note ends on, or nothing when that line fails")
    func total() {
        let engine = CalculatorEngine()
        #expect(SumToolsReview.total(of: engine.evaluate(document: "5\n7\nsum\n2 * 3"))?.id == 2)
        #expect(SumToolsReview.total(of: engine.evaluate(document: "5 km\n7 EUR\nsum")) == nil)
        #expect(SumToolsReview.total(of: engine.evaluate(document: "5\n7\n// done"))?.id == 1)
        #expect(SumToolsReview.total(of: engine.evaluate(document: "a = 5\nyearly total = a + 1")) == nil)
    }
}
