import Combine
import Defaults
import Foundation

struct IndexQuote: Codable, Identifiable {
    let symbol: String
    let name: String
    var value: Double?
    var changePercent: Double?
    var series: [Double]
    var fetchedAt: Date?
    var id: String { symbol }

    static let empty: [IndexQuote] = [
        IndexQuote(symbol: "^GSPC", name: "S&P 500", series: []),
        IndexQuote(symbol: "^IXIC", name: "NASDAQ", series: []),
        IndexQuote(symbol: "^DJI", name: "DOW", series: [])
    ]

    var normalizedSeries: [Double] {
        guard series.count >= 2, let low = series.min(), let high = series.max(), high > low else {
            return [0.5, 0.5]
        }
        return series.map { ($0 - low) / (high - low) }
    }
}

/// The timer and in-flight requests exist only while the deck is open.
@MainActor
final class IndicesManager: ObservableObject {
    static let shared = ReviewRuntime.active ? reviewFixture(session: ReviewNetwork.session) : IndicesManager()
    @Published private(set) var quotes: [IndexQuote]
    private let session: URLSession
    let fixture: Bool
    private var timer: Timer?
    private var refresh: Task<Void, Never>?
    private var isOpen = false
    private var generation = 0
    static let refreshInterval: TimeInterval = 300

    init(session: URLSession = .shared, fixtureQuotes: [IndexQuote]? = nil) {
        self.session = session
        fixture = fixtureQuotes != nil
        if let fixtureQuotes { quotes = fixtureQuotes }
        else if let data = Defaults[.indicesCache].data(using: .utf8),
                let cached = try? JSONDecoder().decode([IndexQuote].self, from: data),
                cached.map(\.symbol) == IndexQuote.empty.map(\.symbol) {
            quotes = cached
        } else { quotes = IndexQuote.empty }
    }

    /// Who wants fresh quotes: the deck while it is open, the full-screen band while it is visible.
    /// One fetcher; it runs while at least one client holds it.
    private var clients: Set<String> = []

    func startTimer() { acquire("deck") }
    func stopTimer() { release("deck") }

    func acquire(_ client: String) {
        guard !fixture else { return }
        clients.insert(client)
        guard !isOpen else { return }
        isOpen = true
        refreshIfStale()
        timer = Timer.scheduledTimer(withTimeInterval: Self.refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshIfStale() }
        }
    }

    func release(_ client: String) {
        clients.remove(client)
        guard clients.isEmpty else { return }
        isOpen = false
        generation += 1
        timer?.invalidate()
        timer = nil
        refresh?.cancel()
        refresh = nil
    }

    func refreshIfStale() {
        guard isOpen, !fixture, refresh == nil else { return }
        let stale = quotes.indices.filter { Date().timeIntervalSince(quotes[$0].fetchedAt ?? .distantPast) >= Self.refreshInterval - 15 }
        guard !stale.isEmpty else { return }
        let generation = self.generation
        refresh = Task { [weak self] in
            guard let self else { return }
            defer { if self.generation == generation { self.refresh = nil } }
            for index in stale {
                guard self.isOpen, !Task.isCancelled else { return }
                let symbol = self.quotes[index].symbol
                do {
                    var components = URLComponents(string: "https://query1.finance.yahoo.com")!
                    components.path = "/v8/finance/chart/\(symbol)"
                    components.queryItems = [URLQueryItem(name: "range", value: "1d"), URLQueryItem(name: "interval", value: "5m")]
                    var request = URLRequest(url: components.url!, timeoutInterval: 6)
                    request.setValue("Mozilla/5.0 (boringNotch)", forHTTPHeaderField: "User-Agent")
                    let (data, response) = try await self.session.data(for: request)
                    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                    let quote = try Self.decode(data, template: self.quotes[index], now: Date())
                    guard self.isOpen, !Task.isCancelled else { return }
                    self.quotes[index] = quote
                    if let json = try? JSONEncoder().encode(self.quotes), let string = String(data: json, encoding: .utf8) {
                        Defaults[.indicesCache] = string
                    }
                } catch {
                    if !Task.isCancelled { NSLog("Indices %@ refresh failed: %@", symbol, String(describing: error)) }
                }
            }
        }
    }

    static func decode(_ data: Data, template: IndexQuote, now: Date) throws -> IndexQuote {
        let envelope = try JSONDecoder().decode(ChartEnvelope.self, from: data)
        guard let result = envelope.chart.result?.first, let price = result.meta.regularMarketPrice, price.isFinite else {
            throw URLError(.cannotParseResponse)
        }
        var quote = template
        quote.value = price
        quote.changePercent = result.meta.regularMarketChangePercent ?? result.meta.chartPreviousClose.flatMap {
            $0 == 0 ? nil : (price - $0) / $0 * 100
        }
        quote.series = resample(result.indicators.quote.first?.close?.compactMap { $0 }.filter(\.isFinite) ?? [])
        quote.fetchedAt = now
        return quote
    }

    static func resample(_ points: [Double]) -> [Double] {
        guard points.count > 40 else { return points }
        return (0..<40).map { index in
            let position = Double(index) * Double(points.count - 1) / 39
            let lower = Int(position), upper = min(lower + 1, points.count - 1)
            return points[lower] + (points[upper] - points[lower]) * (position - Double(lower))
        }
    }

    static func reviewFixture(session: URLSession = .shared) -> IndicesManager {
        var quotes = IndexQuote.empty
        for i in quotes.indices {
            quotes[i].value = [5815.20, 18518.61, 42114.40][i]
            quotes[i].changePercent = [0.42, -0.31, 0.15][i]
            quotes[i].series = ReviewFixtures.series[i]
        }
        return IndicesManager(session: session, fixtureQuotes: quotes)
    }
}

private struct ChartEnvelope: Decodable {
    let chart: Chart
    struct Chart: Decodable { let result: [Result]? }
    struct Result: Decodable {
        let meta: Meta
        let indicators: Indicators
    }
    struct Meta: Decodable {
        let regularMarketPrice: Double?
        let regularMarketChangePercent: Double?
        let chartPreviousClose: Double?
    }
    struct Indicators: Decodable {
        let quote: [Quote]
        struct Quote: Decodable { let close: [Double?]? }
    }
}
