import SwiftUI

struct IndicesCardsView: View {
    @ObservedObject var manager: IndicesManager = .shared
    private let grey = Color.reviewHex(0x8e8e93)

    private func color(_ quote: IndexQuote) -> Color {
        guard let change = quote.changePercent, change != 0 else { return grey }
        return Color.reviewHex(change > 0 ? 0x30d158 : 0xff453a)
    }

    private func lineColor(_ quote: IndexQuote) -> Color {
        quote.series.count < 2 ? grey : color(quote)
    }

    var body: some View {
        HStack(spacing: 8) {
            ForEach(manager.quotes) { quote in
                VStack(alignment: .leading, spacing: 5) {
                    Text(quote.name).font(.system(size: 11, weight: .bold)).foregroundStyle(grey)
                    Text(quote.value.map { $0.formatted(.number.grouping(.automatic).precision(.fractionLength(2)).locale(Locale(identifier: "en_US"))) } ?? "—")
                        .font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                        .monospacedDigit().fixedSize(horizontal: true, vertical: false)
                    Text(changeLabel(quote.changePercent))
                        .font(.system(size: 11, weight: .bold)).foregroundStyle(color(quote)).monospacedDigit()
                    Spacer(minLength: 0)
                    ZStack {
                        SparklineShape(points: (manager.fixture ? quote.series : quote.normalizedSeries), area: true)
                            .fill(LinearGradient(colors: [lineColor(quote).opacity(0.25), lineColor(quote).opacity(0)], startPoint: .top, endPoint: .bottom))
                        SparklineShape(points: (manager.fixture ? quote.series : quote.normalizedSeries))
                            .stroke(lineColor(quote), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    }.frame(width: 68, height: 28)
                }
                .padding(8).frame(width: 84, height: 104)
                .background(Color.reviewHex(0x242426), in: RoundedRectangle(cornerRadius: 12))
            }
        }.frame(width: 268, height: 120, alignment: .center)
    }

    private func changeLabel(_ percent: Double?) -> String {
        guard let percent else { return "—" }
        let prefix = percent > 0 ? "▲ " : percent < 0 ? "▼ " : ""
        return prefix + String(format: "%.2f %%", abs(percent))
    }
}
