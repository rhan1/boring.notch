// ReviewBandRound5.swift — Round 5 design options (the user 12-03 22:0x): (1) what the current project says when its session
// has no task list (today Archie's first words of the last message, e.g. "Can you…"), (2) more colour — each project its
// own colours, (3) running vs idle projects told apart by square count. Render-only; nothing here runs in the live band.
//   boringNotch --render-review <outdir> --band-round5
// Writes <option>-f0…f7.png (the projects area of the left half: 600 × 38 pt at 2x), one cycle of the 1 s clock.
import AppKit
import SwiftUI

@MainActor
enum ReviewBandRound5 {
    typealias K = NotchBandTokens
    enum TextMode { case today, tasksOnly, stateTime, none }
    enum ColorMode { case today, ownColour, ownMix }
    struct Style { var text: TextMode = .today; var color: ColorMode = .today; var running = 3; var idle = 3 }

    /// Per-project colours (proposal): pink stays reserved for "needs you".
    static let projectPalette: [Color] = [0x14ffd6, 0xffd12e, 0x2b6bff, 0x6b5bff, 0xff7a18, 0x12d7ff, 0xb46bff, 0x7dff4a]
        .map { K.hex($0) }
    static func hash(_ s: String) -> Int { s.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xffff } }
    static func own(_ name: String) -> Color { projectPalette[hash(name) % projectPalette.count] }
    static func mix(_ name: String, _ i: Int) -> Color {
        let h = hash(name); let step = 1 + (h / 8) % 3
        return projectPalette[(h + i * step) % projectPalette.count]
    }

    static func now() -> Date { Date(timeIntervalSince1970: 1_796_310_000) }
    static func p(_ name: String, _ st: NotchBandState, task: String? = nil, done: Int? = nil, total: Int? = nil,
                  taskIsDone: Bool = false) -> NotchBandProject {
        NotchBandProject(slug: name.lowercased(), name: name, state: st, task: task, done: done, total: total,
                         lastActive: now(), sessions: ["s"], taskIsDone: taskIsDone)
    }
    // Tonight's band, trimmed to fit the real left half (the "needs you" chip is unchanged by every option, so it is
    // left out): Archie + Antenna running, USAID idle, and you are in GFN Wi-Fi.
    static let others = [p("Archie", .working), p("Antenna", .working), p("USAID", .quiet)]
    static let focusPrompt = p("GFN Wi-Fi", .quiet, task: "Can you…")        // no task list: Archie's prompt words
    static let focusTasks = p("GFN Wi-Fi", .working, task: "Peak-hour test", done: 2, total: 5)

    static func run(out: URL) throws {
        let variants: [(String, Style, NotchBandProject)] = [
            ("baseline", Style(), focusPrompt),
            ("text-tasks", Style(text: .tasksOnly), focusPrompt),
            ("text-tasks-list", Style(text: .tasksOnly), focusTasks),
            ("text-state", Style(text: .stateTime), focusPrompt),
            ("text-none", Style(text: .none), focusTasks),
            ("colour-own", Style(color: .ownColour), focusPrompt),
            ("colour-mix", Style(color: .ownMix), focusPrompt),
            ("count-4-3", Style(running: 4, idle: 3), focusPrompt),
            ("count-4-2", Style(running: 4, idle: 2), focusPrompt),
            ("count-5-1", Style(running: 5, idle: 1), focusPrompt),
            ("together", Style(text: .tasksOnly, color: .ownMix, running: 4, idle: 2), focusPrompt),
        ]
        for (name, style, focus) in variants {
            for f in 0..<8 {
                let t = Double(f) / 8
                try write(Half(style: style, focus: focus, t: t), out, "\(name)-f\(f).png")
            }
        }
        print("RENDER round5 \(variants.count) options × 8 frames, 600x38pt @2x (projects area of the left half)")
    }

    struct Half: View {
        var style: Style; var focus: NotchBandProject; var t: Double
        var body: some View {
            HStack(spacing: 0) {
                HStack(spacing: 10) {
                    ForEach(others) { o in
                        HStack(spacing: 5) {
                            Cluster(p: o, style: style, t: t, size: K.square)
                            Text(o.name).font(K.smallFont).foregroundStyle(o.state == .working ? K.task : K.muted).fixedSize()
                        }
                    }
                    Focused(p: focus, style: style, t: t)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, K.stripPadding)
                .frame(width: 600, height: K.bandHeight, alignment: .leading)
            }
            .frame(width: 600, height: K.bandHeight)
            .background(Color.black)
            .environment(\.notchBandFixedTime, t)
            .environment(\.colorScheme, .dark)
        }
    }

    /// A project's squares under a style.
    struct Cluster: View {
        var p: NotchBandProject; var style: Style; var t: Double; var size: CGFloat
        var body: some View {
            let n = p.state == .working ? style.running : (p.state == .quiet ? style.idle : 3)
            HStack(spacing: K.squareGap) {
                ForEach(0..<n, id: \.self) { i in
                    RoundedRectangle(cornerRadius: K.squareRadius).fill(colour(i).opacity(opacity(i, n)))
                        .frame(width: size, height: size)
                        .overlay(RoundedRectangle(cornerRadius: K.squareRadius).fill(Color.white.opacity(glint(i, n))))
                        .scaleEffect(scale(i, n))
                }
            }
        }
        func colour(_ i: Int) -> Color {
            switch (style.color, p.state) {
            case (_, .needsYou): return K.needsYou
            case (_, .done): return K.done
            case (.today, .working): return K.working
            case (.today, _): return K.quietColor(p.name, i)
            case (.ownColour, _): return own(p.name)
            case (.ownMix, .working):
                // the line dance: each project's colours step along its squares, four steps a second
                return mix(p.name, i + Int(t * 4))
            case (.ownMix, _): return mix(p.name, i)
            }
        }
        func opacity(_ i: Int, _ n: Int) -> Double {
            switch p.state {
            case .needsYou: return NotchBandMotion.pulse(t)
            case .done: return 0.7
            case .working: return 1
            case .quiet:
                let w = NotchBandMotion.twinkle(p.name, i, t)
                return style.color == .today ? w : 0.45 + 0.2 * w           // idle sits back when colour carries identity
            }
        }
        func scale(_ i: Int, _ n: Int) -> Double {
            p.state == .quiet && style.color == .today ? 0.86 + 0.14 * NotchBandMotion.twinkle(p.name, i, t) : 1
        }
        func glint(_ i: Int, _ n: Int) -> Double {
            guard p.state == .working else { return 0 }
            let pos = t / 0.6 * Double(n + 1) - 0.5
            return max(0, 1 - abs(pos - Double(i)) / 0.9) * 0.6
        }
    }

    /// The project you are in, with the text rule under test.
    struct Focused: View {
        var p: NotchBandProject; var style: Style; var t: Double
        var body: some View {
            HStack(spacing: 7) {
                Cluster(p: p, style: style, t: t, size: K.focusSquare)
                Text(p.name).font(K.nameFont).foregroundStyle(K.header).fixedSize()
                let fromList = p.total != nil
                if let d = p.done, let n = p.total, style.text != .none {
                    Text("\(d)/\(n)").font(K.smallFont).foregroundStyle(K.muted).fixedSize()
                }
                switch style.text {
                case .today:
                    if let task = p.task { square; label(task) }
                case .tasksOnly:
                    if fromList, let task = p.task { square; label(task) }
                case .stateTime:
                    if fromList, let task = p.task { square; label(task) }
                    else { Text(p.state == .working ? "working · 3 min" : "idle · 25 min").font(K.smallFont).foregroundStyle(K.muted).fixedSize() }
                case .none:
                    EmptyView()
                }
                if let d = p.done, let n = p.total { NotchBandProgress(done: d, total: n, w: style.text == .none ? 70 : 46) }
            }
        }
        private var square: some View {
            RoundedRectangle(cornerRadius: 1.5).fill(style.color == .today ? K.stateColor(p.state) : own(p.name)).frame(width: 8, height: 8)
        }
        private func label(_ s: String) -> some View {
            Text(s).font(K.labelFont).foregroundStyle(K.task).lineLimit(1).truncationMode(.tail)
                .frame(maxWidth: K.focusTaskMax, alignment: .leading).fixedSize()
        }
    }

    private static func write<V: View>(_ v: V, _ out: URL, _ name: String) throws {
        let r = ImageRenderer(content: v.frame(width: 600, height: 38)); r.scale = 2
        guard let cg = r.cgImage else { throw ReviewError.invalid("round5 render failed: \(name)") }
        guard let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { throw ReviewError.invalid("png") }
        try data.write(to: out.appendingPathComponent(name))
    }
}
