import Foundation

/// The points a market sparkline draws: yesterday's close first, then today's bars.
/// the user 12-04: a red (down) index drew a rising line because the line held only today's bars
/// (two or three right after the open) and the % change is measured from yesterday's close.
/// Starting the line at yesterday's close makes its end sit below its start exactly when the day is down.
enum MarketLine {
    static func series(bars: [Double], previousClose: Double?, maxBars: Int = 40) -> [Double] {
        let today = resample(bars.filter(\.isFinite), to: maxBars)
        guard let previousClose, previousClose.isFinite, previousClose > 0, !today.isEmpty else { return today }
        return [previousClose] + today
    }

    static func resample(_ points: [Double], to count: Int = 40) -> [Double] {
        guard points.count > count, count > 1 else { return points }
        return (0..<count).map { index in
            let position = Double(index) * Double(points.count - 1) / Double(count - 1)
            let lower = Int(position), upper = min(lower + 1, points.count - 1)
            return points[lower] + (points[upper] - points[lower]) * (position - Double(lower))
        }
    }
}
