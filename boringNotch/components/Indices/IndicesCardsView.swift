import SwiftUI

struct IndicesCardsView: View {
    @ObservedObject var manager: IndicesManager = .shared
    private let grey = Color.reviewHex(0x9a9aa0)

    private func color(_ quote: IndexQuote) -> Color {
        guard let change = quote.changePercent, change != 0 else { return grey }
        return Color.reviewHex(change > 0 ? 0x30d158 : 0xff453a)
    }

    private func lineColor(_ quote: IndexQuote) -> Color {
        quote.series.count < 2 ? grey : color(quote)
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(manager.quotes.enumerated()), id: \.element.id) { index, quote in
                HStack(spacing: 10) {
                    Text(quote.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(grey)
                        .frame(width: 58, alignment: .leading)
                        .lineLimit(1)
                    ZStack {
                        SparklineShape(points: (manager.fixture ? quote.series : quote.normalizedSeries), area: true)
                            .fill(LinearGradient(colors: [lineColor(quote).opacity(0.25), lineColor(quote).opacity(0)], startPoint: .top, endPoint: .bottom))
                        SparklineShape(points: (manager.fixture ? quote.series : quote.normalizedSeries))
                            .stroke(lineColor(quote), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    }
                    .frame(width: 72, height: 18)
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(quote.value.map { $0.formatted(.number.grouping(.automatic).precision(.fractionLength(2)).locale(Locale(identifier: "en_US"))) } ?? "—")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .monospacedDigit()
                            .fixedSize(horizontal: true, vertical: false)
                        Text(changeLabel(quote.changePercent))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(color(quote))
                            .monospacedDigit()
                    }
                }
                .padding(.horizontal, 6)
                .frame(width: 268, height: 36)

                if index < manager.quotes.count - 1 {
                    Rectangle()
                        .fill(Color.white.opacity(0.10))
                        .frame(height: 0.5)
                }
            }
        }
        .frame(width: 268, height: 120, alignment: .center)
    }

    private func changeLabel(_ percent: Double?) -> String {
        guard let percent else { return "—" }
        let prefix = percent > 0 ? "▲ " : percent < 0 ? "▼ " : ""
        return prefix + String(format: "%.2f %%", abs(percent))
    }
}
