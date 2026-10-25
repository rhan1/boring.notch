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

