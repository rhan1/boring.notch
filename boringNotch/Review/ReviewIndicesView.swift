import SwiftUI

struct SparklineShape: Shape {
    let points: [Double]
    var area = false
    func path(in rect: CGRect) -> Path {
        guard points.count > 1 else { return Path() }
        var path = Path()
        for (i, point) in points.enumerated() {
            let p = CGPoint(x: rect.minX + rect.width * Double(i) / Double(points.count - 1),
                            y: rect.maxY - rect.height * point)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        if area {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }
}

struct ReviewIndicesView: View {
    enum Variant { case rows, cards }
    let variant: Variant
    private let grey = Color.reviewHex(0x8e8e93)
    private func color(_ index: Int) -> Color {
        Color.reviewHex(ReviewFixtures.indices[index].3 ? 0x30d158 : 0xff453a)
    }
    private func sparkline(_ index: Int, width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            SparklineShape(points: ReviewFixtures.series[index], area: true)
                .fill(LinearGradient(colors: [color(index).opacity(0.25), color(index).opacity(0)], startPoint: .top, endPoint: .bottom))
            SparklineShape(points: ReviewFixtures.series[index])
                .stroke(color(index), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }.frame(width: width, height: height)
    }
    var body: some View {
        Group {
            if variant == .rows {
                VStack(spacing: 0) {
                    ForEach(0..<3) { i in
                        let item = ReviewFixtures.indices[i]
                        HStack(spacing: 4) {
                            Text(item.0).font(.system(size: 12, weight: .bold)).foregroundStyle(grey)
                                .frame(width: 60, alignment: .leading)
                            sparkline(i, width: 72, height: 18)
                            Spacer(minLength: 0)
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(item.1).font(.system(size: 17, weight: .bold)).foregroundStyle(.white)
                                Text(item.2).font(.system(size: 11, weight: .bold)).foregroundStyle(color(i))
                            }.monospacedDigit()
                        }.frame(height: 36)
                    }
                }.padding(.horizontal, 8)
            } else {
                HStack(spacing: 8) {
                    ForEach(0..<3) { i in
                        let item = ReviewFixtures.indices[i]
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.0).font(.system(size: 11, weight: .bold)).foregroundStyle(grey)
                            Text(item.1).font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                                .fixedSize(horizontal: true, vertical: false)
                            Text(item.2).font(.system(size: 11, weight: .bold)).foregroundStyle(color(i))
                            Spacer(minLength: 0)
                            sparkline(i, width: 68, height: 28)
                        }
                        .padding(8).frame(width: 84, height: 104)
                        .background(Color.reviewHex(0x242426), in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
        .frame(width: 280, height: 120)
        .background(Color.reviewHex(0x1c1c1e), in: RoundedRectangle(cornerRadius: 16))
    }
}
