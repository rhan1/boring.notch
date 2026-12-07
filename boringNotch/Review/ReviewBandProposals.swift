// ReviewBandProposals.swift — renders three PROPOSALS on the real band (the user 12-03: "I want to see how number 1,2,3
// would look"). Render-only; nothing here runs in the live band. The band itself is the shipping NotchBandFullView.
//   boringNotch --render-review <outdir> --band-proposals
// Writes glow-f0…f7.png, sweep-f0…f7.png, call-soon.png, call-now-f0…f7.png (1800 × 70 pt at 2x: the 38 pt band plus
// 32 pt of a dark app window below it, so a glow that spills under the notch is visible).
import AppKit
import SwiftUI

@MainActor
enum ReviewBandProposals {
    private static let canvas = CGSize(width: 1800, height: 70)
    private static let appBelow = Color(red: 0.11, green: 0.12, blue: 0.13)   // a dark app window under the bar
    private static let pink = Color(red: 1, green: 0.176, blue: 0.584)        // Archie needsYou 0xff2d95
    private static let green = Color(red: 0.169, green: 1, blue: 0.533)       // Archie done 0x2bff88
    private static let blue = Color(red: 0.169, green: 0.42, blue: 1)         // Archie queued 0x2b6bff

    static func run(out: URL) throws {
        let (layout, _, _, markets) = try ReviewBandRenderer.fixtureLayout()
        for f in 0..<8 {
            let t = Double(f) / 8
            try write(Canvas(t: t) { band(layout, markets, t) } overlay: { NotchGlow(t: t) }, out, "glow-f\(f).png")
            try write(Canvas(t: t) { band(layout, markets, t, alert: t >= 0.6 ? NotchBandAlert(name: "antenna-v3", kind: .done, at: Date()) : nil, alertOpacity: min(1, max(0, (t - 0.5) / 0.25))) } overlay: { FinishSweep(t: t) }, out, "sweep-f\(f).png")
            try write(Canvas(t: t) { band(layout, markets, t, call: CallPill(text: "Call now", sub: "Join", t: t, urgent: true)) } overlay: { EmptyView() }, out, "call-now-f\(f).png")
        }
        try write(Canvas(t: 0) { band(layout, markets, 0, call: CallPill(text: "Call in 8 min", sub: "Weekly sync", t: 0, urgent: false)) } overlay: { EmptyView() }, out, "call-soon.png")
        print("RENDER proposals glow/sweep/call-now 8 frames each + call-soon, 1800x70pt @2x")
    }

    // The shipping band, with an optional extra pill on the right (before the markets).
    @ViewBuilder
    private static func band(_ layout: NotchBandLayout, _ markets: [NotchBandMarket], _ t: Double,
                             alert: NotchBandAlert? = nil, alertOpacity: Double = 1, call: CallPill? = nil) -> some View {
        ZStack(alignment: .trailing) {
            NotchBandFullView(layout: layout, markets: markets, t: t)
            HStack(spacing: 10) {
                if let call { call }
                if let alert { NotchBandAlertPill(alert: alert).opacity(alertOpacity) }
            }
            .padding(.trailing, NotchBandTokens.stripPadding + NotchBandTokens.rightEdgeClearance + marketsWidth(markets) + 18)
            .environment(\.notchBandFixedTime, t)
        }
    }
    private static func marketsWidth(_ m: [NotchBandMarket]) -> CGFloat {
        m.reduce(0) { $0 + NotchBandTokens.width($1.short, NSFont.systemFont(ofSize: 10.5, weight: .semibold))
            + NotchBandTokens.width($1.label, NSFont.systemFont(ofSize: 10.5, weight: .semibold)) + 40 + 10 } + CGFloat(max(m.count - 1, 0)) * 12
    }

    private struct Canvas<B: View, O: View>: View {
        var t: Double
        @ViewBuilder var band: () -> B
        @ViewBuilder var overlay: () -> O
        var body: some View {
            ZStack(alignment: .top) {
                VStack(spacing: 0) { Color.black.frame(height: 38); appBelow.frame(height: 32) }
                band().frame(width: 1800, height: 38)
                overlay()
            }
            .frame(width: 1800, height: 70, alignment: .top)
            .environment(\.colorScheme, .dark)
        }
    }

    /// 1 · A soft pink light along the notch's lower edge while something needs you; it breathes slowly.
    private struct NotchGlow: View {
        var t: Double
        var body: some View {
            let b = 0.55 + 0.45 * (0.5 + 0.5 * sin(t * 2 * .pi))
            let notch = UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10)
            ZStack {
                notch.stroke(pink.opacity(0.9 * b), lineWidth: 6).blur(radius: 9)
                notch.stroke(pink.opacity(0.55 * b), lineWidth: 2).blur(radius: 2)
                notch.fill(Color.black)
            }
            .frame(width: 220, height: 38)
            .position(x: 900, y: 19)
        }
    }

    /// 2 · When a job finishes: one green streak runs left to right along the band's bottom edge (the user 12-07; was a
    /// full-height light), then the "done" pill stays. Same look as the live NotchBandSweepView.
    private struct FinishSweep: View {
        var t: Double
        var body: some View {
            let w: CGFloat = 360
            let x = -w + (1800 + w) * CGFloat(min(1, t / 0.75))
            LinearGradient(stops: [.init(color: green.opacity(0), location: 0), .init(color: green.opacity(0.55), location: 0.75),
                                   .init(color: green, location: 1)], startPoint: .leading, endPoint: .trailing)
                .frame(width: w, height: 2)
                .shadow(color: green.opacity(0.9), radius: 3)
                .position(x: x + w / 2, y: 37)
                .opacity(t < 0.75 ? 1 : 0)
        }
    }

    /// 3 · A calendar event with a video link is coming up: a blue pill 15 min before, pulsing when it starts.
    struct CallPill: View {
        var text: String; var sub: String; var t: Double; var urgent: Bool
        var body: some View {
            HStack(spacing: 6) {
                Circle().fill(blue).frame(width: 6, height: 6).opacity(urgent ? 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 2 * .pi)) : 1)
                Text(text).font(.system(size: 11.5, weight: .bold, design: .monospaced)).foregroundStyle(blue).fixedSize()
                Text(sub).font(.system(size: 11.5)).foregroundStyle(Color(red: 0.9, green: 0.88, blue: 0.97)).fixedSize()
            }
            .padding(.horizontal, 8).frame(height: 22)
            .background(RoundedRectangle(cornerRadius: 6).fill(blue.opacity(urgent ? 0.18 : 0.10)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(blue.opacity(0.5), lineWidth: 1))
        }
    }

    private static func write<V: View>(_ v: V, _ out: URL, _ name: String) throws {
        let r = ImageRenderer(content: v.frame(width: canvas.width, height: canvas.height)); r.scale = 2
        guard let cg = r.cgImage else { throw ReviewError.invalid("proposal render failed: \(name)") }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let data = rep.representation(using: .png, properties: [:]) else { throw ReviewError.invalid("png encode failed") }
        try data.write(to: out.appendingPathComponent(name))
    }
}
