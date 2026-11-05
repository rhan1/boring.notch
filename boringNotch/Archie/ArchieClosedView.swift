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
                               notchWidth: notchWidth + 180, notchHeight: notchHeight)
            }
            HStack(spacing: 0) {
                ArchieWingView(state: state, level: level, time: time, tone: tone, columnHeights: columnHeights).frame(width: 90, height: notchHeight)
                Color.clear.frame(width: notchWidth, height: notchHeight)
                Text(state.label).font(.system(size: 12, weight: .bold))
                    .foregroundStyle(state.glowColors[0]).frame(width: 90, height: notchHeight)
            }
            .frame(width: notchWidth + 180, height: notchHeight)
            .background(.black)
            .clipShape(NotchShape(topCornerRadius: 6, bottomCornerRadius: 14))
        }
        .frame(width: notchWidth + 180 + (includesGlow ? 24 : 0),
               height: notchHeight + (includesGlow ? 12 : 0), alignment: .top)
        .allowsHitTesting(false)
    }
}
