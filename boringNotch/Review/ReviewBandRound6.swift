// ReviewBandRound6.swift — Round 6 design options (the user 12-03 22:5x): CPU and memory load to the RIGHT of the markets.
// Render-only; nothing here runs in the live band.
//   boringNotch --render-review <outdir> --band-round6
// Writes <option>-f0…f7.png: the right part of the band (760 × 38 pt at 2x), eight samples in which the Mac's load
// rises from calm to maxed and falls back, so each design is seen at every level.
import AppKit
import SwiftUI

@MainActor
enum ReviewBandRound6 {
    typealias K = NotchBandTokens
    /// Load colours (proposal): calm teal, busy yellow, maxed red. Market green/red stay for up/down.
    static let calm = K.hex(0x14ffd6), busy = K.hex(0xffd12e), maxed = K.hex(0xff1f4b)
    static func level(_ pct: Double) -> Color { pct >= 80 ? maxed : (pct >= 50 ? busy : calm) }

    static let cpuSeq: [Double] = [12, 25, 48, 70, 92, 96, 60, 30]
    static let memSeq: [Double] = [38, 40, 52, 68, 82, 89, 85, 70]
    /// The last 20 samples before frame f (the line the sparkline draws).
    static func history(_ seq: [Double], _ f: Int) -> [Double] {
        (0..<20).map { k in
            let x = Double(f) - Double(19 - k) * 0.4
            let i = Int(floor(x)), frac = x - floor(x)
            let a = seq[((i % 8) + 8) % 8], b = seq[(((i + 1) % 8) + 8) % 8]
            return a + (b - a) * frac + 3 * sin(Double(k) * 1.7)
        }
    }

    enum Style: CaseIterable { case none, sparks, bars, squares, rings }

    static func run(out: URL) throws {
        let markets = NotchBandFixtures.markets.map { NotchBandMarket(short: $0.short, change: $0.change, series: $0.series) }
        let names: [(Style, String)] = [(.none, "baseline"), (.sparks, "sparks"), (.bars, "bars"), (.squares, "squares"), (.rings, "rings")]
        for (style, name) in names {
            for f in 0..<8 { try write(Right(style: style, markets: markets, f: f), out, "\(name)-f\(f).png") }
        }
        // Crowding check: the shipping right strip with a long calendar title, an alert and the load squares.
        let layout = NotchBandLayout.make(projects: [], focusSlug: nil)
        let call = NotchBandCall(title: "Call Cook County Jury Administration", start: Date().addingTimeInterval(8 * 60))
        let alert = NotchBandAlert(name: "antenna-v3", kind: .done, at: Date())
        for (name, a) in [("crowd-call", [NotchBandAlert]()), ("crowd-call-alert", [alert])] {
            let v = NotchBandStrip(side: .right, layout: layout, markets: markets, width: 790, alerts: a, call: call,
                                   load: NotchBandLoad(cpu: 64, mem: 71))
                .background(Color.black).environment(\.notchBandFixedTime, 0).environment(\.colorScheme, .dark)
            let r = ImageRenderer(content: v.frame(width: 790, height: 38)); r.scale = 2
            if let cg = r.cgImage, let d = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                try d.write(to: out.appendingPathComponent("\(name).png"))
            }
        }
        // 12-04 checks: the idle strip filling the left side, and a just-finished (green) project among others.
        let q = { (n: String, st: NotchBandState) in NotchBandProject(slug: n.lowercased(), name: n, state: st, lastActive: Date(), sessions: []) }
        let idle = NotchBandLayout.make(projects: [q("Archie", .quiet), q("Antenna", .quiet)], focusSlug: "archie")
        let mixed = NotchBandLayout.make(projects: [q("Antenna", .working), q("Archie", .done), q("USAID", .quiet)], focusSlug: "usaid")
        for (name, lay) in [("idle-strip", idle), ("done-green", mixed)] {
            for f in 0..<4 {
                let v = NotchBandStrip(side: .left, layout: lay, markets: markets, width: 790)
                    .background(Color.black).environment(\.notchBandFixedTime, Double(f) / 4).environment(\.colorScheme, .dark)
                let r = ImageRenderer(content: v.frame(width: 790, height: 38)); r.scale = 2
                if let cg = r.cgImage, let d = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                    try d.write(to: out.appendingPathComponent("\(name)-f\(f).png"))
                }
            }
        }
        // Close-up: the left half + notch when everything is idle (8 frames).
        for f in 0..<8 {
            let v = HStack(spacing: 0) {
                NotchBandStrip(side: .left, layout: idle, markets: markets, width: 790)
                UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10).fill(Color(white: 0.06)).frame(width: 220, height: 38)
            }.background(Color.black).environment(\.notchBandFixedTime, Double(f) / 8).environment(\.colorScheme, .dark)
            let r = ImageRenderer(content: v.frame(width: 1010, height: 38)); r.scale = 2
            if let cg = r.cgImage, let d = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                try d.write(to: out.appendingPathComponent("idle-left-f\(f).png"))
            }
        }
        // 12-12: the same close-up while the notch surface is 90 pt wider each side (Archie's wings): the strip pulls back.
        for f in 0..<8 {
            let v = ZStack(alignment: .trailing) {
                HStack(spacing: 0) {
                    NotchBandStrip(side: .left, layout: idle, markets: markets, width: 790, notchReach: 90)
                    Color.clear.frame(width: 220, height: 38)
                }
                UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10).fill(Color(white: 0.06)).frame(width: 310, height: 38)
            }.background(Color.black).environment(\.notchBandFixedTime, Double(f) / 8).environment(\.colorScheme, .dark)
            let r = ImageRenderer(content: v.frame(width: 1010, height: 38)); r.scale = 2
            if let cg = r.cgImage, let d = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                try d.write(to: out.appendingPathComponent("idle-left-wings-f\(f).png"))
            }
        }
        // The whole band when everything is idle (8 frames of the 1 s clock) and with one project just finished.
        for (name, lay) in [("idle-full", idle), ("done-full", mixed)] {
            for f in 0..<8 {
                let v = NotchBandFullView(layout: lay, markets: markets, t: Double(f) / 8).environment(\.colorScheme, .dark)
                let r = ImageRenderer(content: v.frame(width: 1800, height: 38)); r.scale = 2
                if let cg = r.cgImage, let d = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                    try d.write(to: out.appendingPathComponent("\(name)-f\(f).png"))
                }
            }
        }
        print("RENDER round6 \(names.count) options × 8 frames, 760x38pt @2x + crowd checks")
    }

    struct Right: View {
        var style: Style; var markets: [NotchBandMarket]; var f: Int
        var body: some View {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                NotchBandMarkets(markets: markets)
                if style != .none { Spacer().frame(width: 16); Load(style: style, f: f) }
                Spacer().frame(width: K.rightEdgeClearance)
            }
            .padding(.trailing, K.stripPadding)
            .frame(width: 760, height: K.bandHeight)
            .background(Color.black)
            .overlay(alignment: .trailing) {          // the system's own dot at the far right of the bar, for scale
                Circle().fill(K.hex(0x5a5aff)).frame(width: 7, height: 7).padding(.trailing, 6)
            }
            .environment(\.colorScheme, .dark)
        }
    }

    struct Load: View {
        var style: Style; var f: Int
        var cpu: Double { cpuSeq[f] }
        var mem: Double { memSeq[f] }
        var body: some View {
            switch style {
            case .none: EmptyView()
            case .sparks:
                HStack(spacing: 12) { spark("CPU", cpu, cpuSeq); spark("MEM", mem, memSeq) }
            case .bars:
                HStack(spacing: 12) { bar("CPU", cpu); bar("MEM", mem) }
            case .squares:
                VStack(alignment: .leading, spacing: 3) { squares("CPU", cpu); squares("MEM", mem) }
            case .rings:
                HStack(spacing: 10) { ring("CPU", cpu); ring("MEM", mem) }
            }
        }
        private func label(_ s: String) -> some View { Text(s).font(K.marketFont).foregroundStyle(K.marketName).fixedSize() }
        private func pct(_ v: Double) -> some View {
            Text("\(Int(v.rounded()))%").font(K.marketFont).foregroundStyle(level(v)).monospacedDigit()
                .frame(width: 30, alignment: .trailing)
        }
        /// A · Same shape as a market: name · % · line of the last minute.
        private func spark(_ name: String, _ v: Double, _ seq: [Double]) -> some View {
            HStack(spacing: 5) {
                label(name); pct(v)
                FixedSpark(series: history(seq, f), color: level(v)).frame(width: 40, height: 14)
            }
        }
        /// B · A short bar that fills with load.
        private func bar(_ name: String, _ v: Double) -> some View {
            HStack(spacing: 5) {
                label(name)
                ZStack(alignment: .leading) {
                    Capsule().fill(K.track).frame(width: 44, height: 5)
                    Capsule().fill(level(v)).frame(width: 44 * CGFloat(v / 100), height: 5)
                }
                pct(v)
            }
        }
        /// C · Archie squares: ten per row, lit by load, no numbers.
        private func squares(_ name: String, _ v: Double) -> some View {
            HStack(spacing: 5) {
                Text(name).font(.system(size: 8.5, weight: .semibold)).foregroundStyle(K.marketName).frame(width: 24, alignment: .leading)
                HStack(spacing: 2) {
                    ForEach(0..<10, id: \.self) { i in
                        let lit = Double(i) < (v / 10).rounded()
                        RoundedRectangle(cornerRadius: 1.5).fill(lit ? level(v) : Color.white.opacity(0.10)).frame(width: 7, height: 7)
                    }
                }
            }
        }
        /// D · A small ring that closes with load.
        private func ring(_ name: String, _ v: Double) -> some View {
            HStack(spacing: 5) {
                label(name)
                ZStack {
                    Circle().stroke(K.track, lineWidth: 3)
                    Circle().trim(from: 0, to: v / 100).stroke(level(v), style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                }.frame(width: 16, height: 16)
                pct(v)
            }
        }
    }

    /// The market sparkline, but on a fixed 0–100 scale so a calm line sits low and a maxed one high.
    struct FixedSpark: View {
        var series: [Double]; var color: Color
        var body: some View {
            GeometryReader { g in
                let pts = series.enumerated().map {
                    CGPoint(x: g.size.width * CGFloat($0.offset) / CGFloat(max(series.count - 1, 1)),
                            y: g.size.height * (1 - CGFloat(min(max($0.element, 0), 100) / 100)))
                }
                ZStack {
                    Path { p in p.move(to: CGPoint(x: 0, y: g.size.height)); pts.forEach { p.addLine(to: $0) }; p.addLine(to: CGPoint(x: g.size.width, y: g.size.height)); p.closeSubpath() }
                        .fill(LinearGradient(colors: [color.opacity(0.25), color.opacity(0)], startPoint: .top, endPoint: .bottom))
                    Path { p in p.addLines(pts) }.stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                }
            }
        }
    }

    private static func write<V: View>(_ v: V, _ out: URL, _ name: String) throws {
        let r = ImageRenderer(content: v.frame(width: 760, height: 38)); r.scale = 2
        guard let cg = r.cgImage else { throw ReviewError.invalid("round6 render failed: \(name)") }
        guard let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { throw ReviewError.invalid("png") }
        try data.write(to: out.appendingPathComponent(name))
    }
}
