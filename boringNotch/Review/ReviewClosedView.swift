import SwiftUI

enum ReviewVoiceState: String, CaseIterable {
    case listening, speaking, thinking
    var label: String { rawValue.capitalized }
    var color: Color { Color.reviewHex(self == .speaking ? 0x38bdf8 : 0xb9a7ff) }
}

struct ReviewClosedView: View {
    let frame: NSImage
    let state: ReviewVoiceState
    var tall = false
    var body: some View {
        HStack(spacing: 0) {
            Image(nsImage: frame).resizable().scaledToFit()
                .frame(width: tall ? 120 : 76, height: tall ? 36 : 30)
                .frame(width: 90).clipped()
            Color.clear.frame(width: 224)
            Text(state.label).font(.system(size: 12, weight: .bold))
                .foregroundStyle(state.color).frame(width: 90)
        }
        .frame(width: 404, height: tall ? 52 : 38)
        .background(Color.black)
        .clipShape(NotchShape(topCornerRadius: 6, bottomCornerRadius: 14))
    }
}

/// All glow pixels are outside the opaque hardware silhouette, on the screen.
/// Half-point concentric native strokes make an exact 12pt radial feather.
struct ReviewGlowView: View {
    let frame: NSImage
    let state: ReviewVoiceState
    let opacity: Double
    var wings = false
    private let band: CGFloat = 12
    var body: some View {
        ZStack(alignment: .top) {
            // Fixed dark wallpaper context makes the outer feather visible without inventing UI.
            Color.reviewHex(0x121019)
            ZStack {
                ForEach(Array((1...24).reversed()), id: \.self) { step in
                    let distance = Double(step) / 2
                    let near = pow(1 - (distance - 0.5) / 12, 2)
                    let far = pow(1 - distance / 12, 2)
                    NotchShape(topCornerRadius: 6, bottomCornerRadius: 14)
                        .stroke(state.color.opacity((near - far) / (1 - far)), lineWidth: Double(step))
                }
            }
            .compositingGroup()
            .opacity(opacity * (state == .thinking ? 0.6 : 1))
            .frame(width: 224, height: 38).padding(.top, band)
            NotchShape(topCornerRadius: 6, bottomCornerRadius: 14)
                .fill(Color.black).frame(width: 224, height: 38).padding(.top, band)
            if wings {
                ReviewClosedView(frame: frame, state: state).padding(.top, band)
            }
        }
        .frame(width: wings ? 428 : 248, height: 62)
        .clipped()
    }
}
