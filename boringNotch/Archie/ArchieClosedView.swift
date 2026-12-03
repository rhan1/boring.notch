import SwiftUI

/// The reusable real closed surface. Live ContentView uses its contents inside
/// the existing mask, and the glow as a separate, non-interactive outer layer.
struct ArchieClosedView: View {
    let state: ArchieVoiceState
    let level: Double
    var notchWidth: CGFloat = 224
    var notchHeight: CGFloat = 38
    var time: Double? = nil
    var glowPhase: Double? = nil
    var includesGlow = true
    var tone: Double = 0.5
    var columnHeights: [Double] = []
    /// Archie's notice ("Groq not responding"), shown instead of the state word; the wings widen to fit it.
    var notice: String? = nil

    static let wingBase: CGFloat = 90
    static let noticeColor = Color(red: 1, green: 0.27, blue: 0.23)
    /// Width of each wing: 90 pt, or wide enough for the notice (both wings grow so the notch stays centred).
    static func wing(notice: String?) -> CGFloat {
        guard let notice else { return wingBase }
        let w = (notice as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: .bold)]).width
        return max(wingBase, min(240, ceil(w) + 20))
    }

    var body: some View {
        if let time, let glowPhase { surface(time: time, phase: glowPhase) }
        else {
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                let seconds = timeline.date.timeIntervalSinceReferenceDate
                surface(time: seconds, phase: seconds.truncatingRemainder(dividingBy: 6) / 6)
            }
        }
    }

    @ViewBuilder private func surface(time: Double, phase: Double) -> some View {
        ZStack(alignment: .top) {
            if includesGlow {
                ArchieGlowView(state: state, level: level, phase: phase, time: time,
                               notchWidth: notchWidth + 2 * Self.wing(notice: notice), notchHeight: notchHeight)
            }
            HStack(spacing: 0) {
                let wing = Self.wing(notice: notice)
                ArchieWingView(state: state, level: level, time: time, tone: tone, columnHeights: columnHeights)
                    .frame(width: Self.wingBase, height: notchHeight).frame(width: wing, alignment: .trailing)
                Color.clear.frame(width: notchWidth, height: notchHeight)
                Group {
                    if let notice {
                        Text(notice).font(.system(size: 12, weight: .bold)).foregroundStyle(Self.noticeColor).lineLimit(1).fixedSize()
                    } else {
                        Text(state.label).font(.system(size: 12, weight: .bold)).foregroundStyle(state.glowColors[0])
                    }
                }.frame(width: wing, height: notchHeight)
            }
            .frame(width: notchWidth + 2 * Self.wing(notice: notice), height: notchHeight)
            .background(.black)
            .clipShape(NotchShape(topCornerRadius: 6, bottomCornerRadius: 14))
        }
        .frame(width: notchWidth + 2 * Self.wing(notice: notice) + (includesGlow ? 24 : 0),
               height: notchHeight + (includesGlow ? 12 : 0), alignment: .top)
        .allowsHitTesting(false)
    }
}
