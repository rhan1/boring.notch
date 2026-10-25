import SwiftUI

/// Round-3 ReviewGlowView's 24 half-point concentric feather strokes.
/// The clipping rectangle starts exactly at the notch's top edge (y=0).
struct ArchieGlowView: View {
    let state: ArchieVoiceState
    let level: Double
    let phase: Double
    var time: Double? = nil
    var notchWidth: CGFloat = 404
    var notchHeight: CGFloat = 38

    private var opacity: Double {
        state == .thinking ? 0.525 + 0.175 * sin((time ?? phase * 6) / 1.8 * .pi * 2) : 0.35 + 0.5 * level
    }
    var body: some View {
        let gradient = AngularGradient(colors: state.glowColors + [state.glowColors[0]],
                                       center: .center, angle: .degrees(phase * 360))
        ZStack(alignment: .top) {
            ZStack {
                ForEach(Array((1...24).reversed()), id: \.self) { step in
                    let distance = Double(step) / 2
                    let near = pow(1 - (distance - 0.5) / 12, 2)
                    let far = pow(1 - distance / 12, 2)
                    NotchShape(topCornerRadius: 6, bottomCornerRadius: 14)
                        .stroke(gradient, lineWidth: Double(step))
                        .opacity((near - far) / (1 - far))
                }
            }
            .compositingGroup().opacity(opacity)
            .frame(width: notchWidth, height: notchHeight)
        }
        .frame(width: notchWidth + 24, height: notchHeight + 12, alignment: .top)
        .clipped()
        .allowsHitTesting(false)
    }
}
