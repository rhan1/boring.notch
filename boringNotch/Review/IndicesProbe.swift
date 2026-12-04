import Foundation

/// Offline parser controls; never constructs a live manager or sends a request.
@MainActor
enum IndicesProbe {
    static func run() -> Never {
        do {
            let template = IndexQuote.empty[0]
            let json = #"{"chart":{"result":[{"meta":{"regularMarketPrice":101,"chartPreviousClose":100},"indicators":{"quote":[{"close":[99,null,100,101]}]}}]}}"#.data(using: .utf8)!
            let quote = try IndicesManager.decode(json, template: template, now: Date(timeIntervalSince1970: 0))
            precondition(quote.value == 101 && quote.changePercent == 1 && quote.series == [100, 99, 100, 101])
            let points = IndicesManager.resample((0..<81).map(Double.init))
            precondition(points.count == 40 && points.first == 0 && points.last == 80)
            precondition(template.normalizedSeries == [0.5, 0.5])
            do {
                _ = try IndicesManager.decode(Data("{}".utf8), template: template, now: Date())
                preconditionFailure("Known-bad JSON accepted")
            } catch { print("INDICES RED malformed_json=rejected") }
            print("INDICES GREEN nulls_dropped=1 fallback_percent=1 resample=40 endpoints=1 empty_flat=1 network=0")
            exit(0)
        } catch { fputs("Indices probe failed: \(error)\n", stderr); exit(1) }
    }
}
