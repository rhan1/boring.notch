// Market sparkline shape (the user 12-04: S&P ▼0.51 % drew a rising line five minutes after the open).
import XCTest

final class MarketLineTests: XCTestCase {
    /// Same min…max stretch the cards and the band draw with; 0 = bottom, 1 = top.
    private func drawn(_ s: [Double]) -> [Double] {
        guard let lo = s.min(), let hi = s.max(), hi > lo else { return s.map { _ in 0.5 } }
        return s.map { ($0 - lo) / (hi - lo) }
    }

    /// The screenshot case: gap down from 7,405.98, two bars that bounce 7,360 → 7,368.06 (▼0.51 %).
    func testTwoBarGapDownDayDrawsFalling() {
        let bars = [7360.0, 7368.06], prev = 7405.98
        // RED: the old line (today's bars only) rises to the top while the day is down.
        XCTAssertEqual(drawn(bars), [0, 1])
        // GREEN: anchored at yesterday's close, the line starts at the top and ends lower.
        let line = drawn(MarketLine.series(bars: bars, previousClose: prev))
        XCTAssertEqual(line.count, 3)
        XCTAssertEqual(line.first, 1)
        XCTAssertLessThan(line.last!, line.first!)
    }

    func testDirectionMatchesChangeSign() {
        for (bars, prev) in [([7360.0, 7368.06], 7405.98), ([51338.0, 51307.0, 51311.0], 51156.87),
                             ([24520.0, 24500.0, 24508.0], 24773.02), ([101.0, 99.0, 102.0], 100.0)] {
            let s = MarketLine.series(bars: bars, previousClose: prev)
            let up = bars.last! > prev
            XCTAssertEqual(s.last! > s.first!, up, "bars \(bars) prev \(prev)")
        }
    }

    func testFallbacksAndResample() {
        XCTAssertEqual(MarketLine.series(bars: [1, 2], previousClose: nil), [1, 2])
        XCTAssertEqual(MarketLine.series(bars: [], previousClose: 5), [])
        XCTAssertEqual(MarketLine.series(bars: [1, .nan, 2], previousClose: 0), [1, 2])
        let long = MarketLine.series(bars: (0..<81).map(Double.init), previousClose: 100)
        XCTAssertEqual(long.count, 41)
        XCTAssertEqual(long.first, 100); XCTAssertEqual(long[1], 0); XCTAssertEqual(long.last, 80)
    }
}
