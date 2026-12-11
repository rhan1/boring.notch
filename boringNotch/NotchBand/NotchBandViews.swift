// NotchBandViews.swift — the full-screen band, ported from the approved round-4 option-2 render
// (~/.claude/plans/notch-band-1203/tools/round3.swift `OptFocus` / `ProjDots` mode 2 / `ProjChip` / `MiniProgress` /
// `MiniMarkets`, and tools/shared.swift `T` / `WorkingLine` / `Spark` / `Band`). Fonts, sizes, spacings and colours
// are kept exactly; the one approved change is the user's round-4 note: every project shows a fixed cluster of three squares.
import AppKit
import SwiftUI

/// Archie's tokens copied by value (ArchieMac/UI/DesignTokens.swift, PeekTokens.swift), named.
enum NotchBandTokens {
    static func hex(_ v: UInt32, _ a: Double = 1) -> Color {
        Color(.sRGB, red: Double((v >> 16) & 0xff) / 255, green: Double((v >> 8) & 0xff) / 255, blue: Double(v & 0xff) / 255, opacity: a)
    }
    // State colours (DesignTokens): working, waiting-for-you (pink), done.
    static let working = hex(0xff7a18)
    static let needsYou = hex(0xff2d95)
    static let done = hex(0x2bff88)
    /// Archie's blocked/error red (DesignTokens.blockedError) for stalled / failed run alerts.
    static let alertRed = hex(0xff1f4b)
    /// Archie's queued blue (DesignTokens.queued) for the next-call countdown.
    static let callBlue = hex(0x2b6bff)
    // Peek text colours (PeekTokens).
    static let header = hex(0xf2edff)
    static let muted = hex(0x8f86c9)
    static let task = hex(0xe6e0f7)
    static let track = Color.white.opacity(0.12)
    /// Quiet squares never use the three state colours: Archie's yellow, blue, violet swarm slots + listen-teal,
    /// speak-violet, think-cyan.
    /// Archie's full idle palette (DesignTokens.swarmPalette), used only by the idle colour strip.
    static let swarmPalette: [Color] = [hex(0xff2d95), hex(0xff7a18), hex(0x2bff88), hex(0xffd12e), hex(0x2b6bff), hex(0x3b2fb8)]
    /// Idle colour strip: 3 rows of 9 pt squares (fills the 38 pt bar like the Archie bar), 3 pt gap.
    static let swarmRows = 1, swarmCols = 30   // the user 12-04: "make the strip one row"
    static let swarmSquare: CGFloat = 9, swarmGap: CGFloat = 3
    static let quietPalette: [Color] = [hex(0xffd12e), hex(0x2b6bff), hex(0x14ffd6), hex(0x6b5bff), hex(0x12d7ff), hex(0x3b2fb8)]
    // Markets (IndicesCardsView).
    /// Load colours (round 6): calm teal < 50 %, busy yellow < 80 %, maxed red.
    static func loadColor(_ pct: Double) -> Color { pct >= 80 ? alertRed : (pct >= 50 ? hex(0xffd12e) : hex(0x14ffd6)) }
    static let marketUp = hex(0x30d158)
    static let marketDown = hex(0xff453a)
    static let marketName = hex(0x9a9aa0)
    // Fonts (peek): name, detail, task.
    static let nameFont = Font.system(size: 11.5, weight: .bold, design: .monospaced)
    static let smallFont = Font.system(size: 10, design: .monospaced)
    static let labelFont = Font.system(size: 11.5, weight: .regular)
    static let marketFont = Font.system(size: 10.5, weight: .semibold)
    // AppKit twins for measuring the left strip.
    static let smallNS = NSFont.monospacedSystemFont(ofSize: 10, weight: .regular)
    static let nameNS = NSFont.monospacedSystemFont(ofSize: 11.5, weight: .bold)
    static let labelNS = NSFont.systemFont(ofSize: 11.5, weight: .regular)
    // Geometry.
    static let squares = 3
    static let square: CGFloat = 9
    static let focusSquare: CGFloat = 10
    static let squareGap: CGFloat = 3
    static let squareRadius: CGFloat = 2
    static let stripPadding: CGFloat = 14
    /// Clear of the system dot at the far right of the bar (a Window Server indicator at x 1769–1797 pt, seen live 12-03).
    static let rightEdgeClearance: CGFloat = 24
    static let bandHeight: CGFloat = 38
    static let chipTaskMax: CGFloat = 200
    static let focusTaskMax: CGFloat = 200
    static let focusBarWidth: CGFloat = 70
    /// Kept free beside the notch on the left: Archie's open dictation view reaches ~90 pt into each strip.
    static let notchClearance: CGFloat = 100
    /// Idle colour strip only (the user 12-12: "can we extend the idle bar closer to the notch?"): it runs up to this gap
    /// from the notch. Chips and text keep `notchClearance`.
    static let idleNotchGap: CGFloat = 10
    /// While the notch surface is wider than the bare notch (Archie wings, a notice, music, battery, open notch) the idle
    /// squares under it, plus this margin, are hidden — the 24 pt that used to sit between the strip and a 90 pt wing.
    static let idleReachMargin: CGFloat = 24
    /// Idle squares for a left strip `panelWidth` wide whose notch surface reaches `notchReach` pt into it:
    /// `total` are laid out (to `idleNotchGap` from the notch), the first `shown` are visible.
    static func idleColumns(panelWidth: CGFloat, notchReach: CGFloat) -> (total: Int, shown: Int) {
        func fit(_ limit: CGFloat) -> Int { max(0, Int((limit - stripPadding + swarmGap) / (swarmSquare + swarmGap))) }
        let total = max(swarmCols, fit(panelWidth - idleNotchGap))
        return (total, notchReach > 0.5 ? min(total, fit(panelWidth - notchReach - idleReachMargin)) : total)
    }
    /// TimelineView cadence: ≤ 15 fps.
    static let frameInterval: TimeInterval = 1.0 / 15
    /// One animation cycle (pulse, twinkle, glint, sweep). 1 s blinked too fast live (the user 12-08: "blinks really fast.
    /// Can we slow down a little bit?") → 2 s.
    static let motionPeriod: TimeInterval = 2

    /// Round 5 (the user 12-03 picked "a color mix per project, dancing while it runs"): every project gets its own mix
    /// of these; pink stays reserved for "needs you" and green for "done".
    static let projectPalette: [Color] = [0x14ffd6, 0xffd12e, 0x2b6bff, 0x6b5bff, 0xff7a18, 0x12d7ff, 0xb46bff, 0x7dff4a].map { hex($0) }
    static func nameHash(_ s: String) -> Int { s.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xffff } }
    /// Square `i` of a project's mix; `step` shifts the mix along the squares (the running "line dance").
    static func mixColor(_ name: String, _ i: Int, step: Int = 0) -> Color {
        let h = nameHash(name), stride = 1 + (h / 8) % 3
        return projectPalette[(h + (i + step) * stride) % projectPalette.count]
    }
    static func quietColor(_ name: String, _ i: Int) -> Color {
        quietPalette[(name.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } &+ i * 7) % quietPalette.count]
    }
    static func stateColor(_ s: NotchBandState) -> Color {
        switch s { case .working: working; case .needsYou: needsYou; case .done: done; case .quiet: muted }
    }
    static func width(_ s: String, _ font: NSFont) -> CGFloat {
        ceil((s as NSString).size(withAttributes: [.font: font]).width)
    }
}

private typealias K = NotchBandTokens

/// Render-only masks for the pixel gates (ReviewBandRenderer); the live band always uses the default (draw all).
struct NotchBandRenderFilter: Equatable {
    var text = true
    var shapes = true
    /// When set, only squares of these states draw and every other shape is hidden.
    var squareStates: Set<NotchBandState>?
    func showsText() -> Double { text ? 1 : 0 }
    func showsShapes() -> Double { shapes && squareStates == nil ? 1 : 0 }
    func showsSquares(_ s: NotchBandState) -> Double { shapes && (squareStates?.contains(s) ?? true) ? 1 : 0 }
}

private struct NotchBandRenderFilterKey: EnvironmentKey { static let defaultValue = NotchBandRenderFilter() }
extension EnvironmentValues {
    var notchBandRenderFilter: NotchBandRenderFilter {
        get { self[NotchBandRenderFilterKey.self] }
        set { self[NotchBandRenderFilterKey.self] = newValue }
    }
}

private struct NotchBandFixedTimeKey: EnvironmentKey { static let defaultValue: Double? = nil }
private struct NotchBandPausedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Renders pin the animation phase (0 ..< 1); the live band leaves it nil and runs on the clock.
    var notchBandFixedTime: Double? {
        get { self[NotchBandFixedTimeKey.self] }
        set { self[NotchBandFixedTimeKey.self] = newValue }
    }
    /// True while the band is hidden: every animated leaf stops ticking.
    var notchBandPaused: Bool {
        get { self[NotchBandPausedKey.self] }
        set { self[NotchBandPausedKey.self] = newValue }
    }
}

/// Text that honours the render filter.
private struct BandText: View {
    @Environment(\.notchBandRenderFilter) private var filter
    var text: Text
    init(_ s: String) { text = Text(s) }
    var body: some View { text.opacity(filter.showsText()) }
}
private extension View {
    func bandShape(_ f: NotchBandRenderFilter) -> some View { opacity(f.showsShapes()) }
}

/// The peek's working line: a hairline track with a white specular band travelling across (PeekWorkingBarLine).
struct NotchBandWorkingLine: View {
    var t: Double; var width: CGFloat; var color: Color = .white
    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(K.track).frame(width: width, height: 2)
            let (band, x) = NotchBandMotion.sweep(width: width, t)
            Capsule().fill(LinearGradient(colors: [color.opacity(0), color.opacity(0.95), color.opacity(0)], startPoint: .leading, endPoint: .trailing))
                .frame(width: band, height: 2).offset(x: x)
                .mask(Capsule().frame(width: width, height: 2).frame(maxWidth: .infinity, alignment: .leading))
        }.frame(width: width, height: 2, alignment: .leading).clipped()
    }
}

/// Sparkline drawn like IndicesCardsView: 1.5 pt line over a 25 % → 0 fill.
struct NotchBandSpark: View {
    var series: [Double]; var color: Color
    var body: some View {
        GeometryReader { g in
            let lo = series.min() ?? 0, hi = series.max() ?? 1, span = max(hi - lo, 0.0001)
            let pts = series.enumerated().map {
                CGPoint(x: g.size.width * CGFloat($0.offset) / CGFloat(max(series.count - 1, 1)),
                        y: g.size.height * (1 - CGFloat(($0.element - lo) / span)))
            }
            ZStack {
                Path { p in p.move(to: CGPoint(x: 0, y: g.size.height)); pts.forEach { p.addLine(to: $0) }; p.addLine(to: CGPoint(x: g.size.width, y: g.size.height)); p.closeSubpath() }
                    .fill(LinearGradient(colors: [color.opacity(0.25), color.opacity(0)], startPoint: .top, endPoint: .bottom))
                Path { p in p.addLines(pts) }.stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

/// Three squares; the whole cluster follows the project's most urgent state (rule 2).
struct NotchBandSquares: View {
    @Environment(\.notchBandRenderFilter) private var filter
    @Environment(\.notchBandFixedTime) private var fixed
    @Environment(\.notchBandPaused) private var paused
    var project: NotchBandProject; var size: CGFloat = K.square
    var body: some View {
        Group {
            // Renders pin the phase and draw in SwiftUI; the live band draws the same math in layers.
            if let fixed { cluster(fixed) } else { NotchBandLiveSquares(project: project, size: size, paused: paused) }
        }
        .frame(width: CGFloat(K.squares) * size + CGFloat(K.squares - 1) * K.squareGap, height: size)
        .opacity(filter.showsSquares(project.state))
    }
    private func cluster(_ t: Double) -> some View {
        HStack(spacing: K.squareGap) {
            ForEach(0..<K.squares, id: \.self) { i in
                let st = project.state
                let c = NotchBandMotion.squareColor(project, i, step: NotchBandMotion.danceStep(t))
                let (o, scale) = NotchBandMotion.square(project, i, t)
                RoundedRectangle(cornerRadius: K.squareRadius).fill(c.opacity(o)).frame(width: size, height: size)
                    .overlay(RoundedRectangle(cornerRadius: K.squareRadius).fill(Color.white.opacity(st == .working ? NotchBandMotion.glint(i, t) : 0)))
                    .scaleEffect(scale)
            }
        }
    }
}

/// Progress (the user 12-04: "that archie line is blank. I have never seen it do anything"): one segment per task — done solid
/// orange, in progress dim orange, not started an empty track — and, while the project works, the highlight sweeps the
/// WHOLE bar (it used to run only over the done part, so with nothing done it never moved).
struct NotchBandProgress: View {
    @Environment(\.notchBandRenderFilter) private var filter
    @Environment(\.notchBandFixedTime) private var fixed
    @Environment(\.notchBandPaused) private var paused
    var done: Int; var total: Int; var active: Int = 0; var working: Bool = false; var w: CGFloat = 46
    var body: some View {
        let n = max(total, 1), gap: CGFloat = n > 14 ? 0 : 2
        let seg = (w - gap * CGFloat(n - 1)) / CGFloat(n)
        ZStack(alignment: .leading) {
            HStack(spacing: gap) {
                ForEach(0..<n, id: \.self) { i in
                    Capsule().fill(i < done ? K.working.opacity(0.95) : i < done + active ? K.working.opacity(0.42) : K.track)
                        .frame(width: seg, height: 3)
                }
            }
            if working {
                Group {
                    if let fixed { NotchBandWorkingLine(t: fixed, width: w) } else { NotchBandLiveSweep(width: w, paused: paused) }
                }
                .frame(width: w, height: 2).opacity(fixed == nil ? 1 : 0.9)
            }
        }
        .frame(width: w, height: 3)
        .bandShape(filter)
    }
}

/// A project that needs you: squares · name · pulsing dot · what it waits on (12-04: no "needs you" text).
struct NotchBandChip: View {
    @Environment(\.notchBandRenderFilter) private var filter
    @Environment(\.notchBandFixedTime) private var fixed
    @Environment(\.notchBandPaused) private var paused
    var project: NotchBandProject
    var body: some View {
        HStack(spacing: 6) {
            NotchBandSquares(project: project)
            BandText(project.name).font(K.nameFont).foregroundStyle(K.header).fixedSize()
            // the user 12-03 live: no task text in the chip — "just name the project and then needs you".
            HStack(spacing: 4) {
                Group {
                    if let fixed { Circle().fill(K.needsYou).opacity(NotchBandMotion.pulse(fixed)) } else { NotchBandLivePulse(paused: paused) }
                }.frame(width: 6, height: 6).bandShape(filter)
                // the user 12-04: no "needs you" — the pink chip already says it; just what it waits on ("review page").
                if let why = project.waitingFor {
                    BandText(why).font(K.nameFont).foregroundStyle(K.needsYou).fixedSize()
                }
            }
        }
        .padding(.horizontal, 7).frame(height: 24)
        .background(RoundedRectangle(cornerRadius: 7).fill(K.needsYou.opacity(0.10)).bandShape(filter))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(K.needsYou.opacity(0.5), lineWidth: 1).bandShape(filter))
    }

    static func width(_ p: NotchBandProject) -> CGFloat {
        let w: CGFloat = 14 + 33 + 6 + K.width(p.name, K.nameNS)
        return w + 6 + 6 + (p.waitingFor.map { 4 + K.width($0, K.nameNS) } ?? 0)
    }
}

/// One market: short name · 40×14 sparkline · signed % with two decimals. No level, no "bp".
struct NotchBandMarket: Identifiable, Equatable {
    var short: String; var change: Double?; var series: [Double]
    var id: String { short }
    static let shortNames = ["S&P 500": "S&P", "NASDAQ": "NDQ", "DOW": "DOW"]
    static func from(_ q: IndexQuote) -> NotchBandMarket {
        NotchBandMarket(short: shortNames[q.name] ?? q.name, change: q.changePercent, series: q.series)
    }
    var label: String {
        guard let change else { return "—" }
        return String(format: "%@%.2f%%", change >= 0 ? "+" : "−", abs(change))
    }
}

struct NotchBandMarkets: View {
    @Environment(\.notchBandRenderFilter) private var filter
    var markets: [NotchBandMarket]
    var body: some View {
        HStack(spacing: 12) {
            ForEach(markets) { m in
                let c: Color = m.change == nil ? K.marketName : (m.change! >= 0 ? K.marketUp : K.marketDown)
                HStack(spacing: 5) {
                    // the user 12-03: name · % · sparkline (the line after the number).
                    BandText(m.short).font(K.marketFont).foregroundStyle(K.marketName).fixedSize()
                    BandText(m.label).font(K.marketFont).foregroundStyle(c).fixedSize()
                    if m.series.count >= 2 { NotchBandSpark(series: m.series, color: c).frame(width: 40, height: 14).bandShape(filter) }
                }
            }
        }
    }
}

/// LEFT strip, from the far-left edge (the user 12-03 live: "all the way to the left"): the needs-you chip, then the other
/// projects most urgent first, then "+N". When nothing is working or waiting on the user: the Archie colour strip.
struct NotchBandLeft: View {
    @Environment(\.notchBandFixedTime) private var fixed
    @Environment(\.notchBandPaused) private var paused
    var layout: NotchBandLayout; var archieOff = false; var alerts: [NotchBandAlert] = []
    /// The left strip's full width (the user 12-04: "one long strip with different colors and animating"; 12-12: it runs
    /// nearly to the notch) and how far the notch surface reaches into it right now (0 = bare notch).
    var panelWidth: CGFloat = 0; var notchReach: CGFloat = 0
    private var swarm: (total: Int, shown: Int) {
        panelWidth > 0 ? K.idleColumns(panelWidth: panelWidth, notchReach: notchReach) : (K.swarmCols, K.swarmCols)
    }
    var body: some View {
        if archieOff {
            // Archie is not running: say so instead of the "all quiet" colour strip (the user 12-03 review, item 3).
            HStack(spacing: 6) {
                Circle().stroke(K.muted, lineWidth: 1).frame(width: 7, height: 7)
                BandText("Archie off").font(K.smallFont).foregroundStyle(K.muted).fixedSize()
            }
        } else if layout.idle {
            Group {
                if let fixed { NotchBandSwarm(t: fixed, cols: swarm.total, shown: swarm.shown) }
                else { NotchBandLiveSwarm(rows: K.swarmRows, cols: swarm.total, shown: swarm.shown, size: K.swarmSquare, gap: K.swarmGap, paused: paused) }
            }
            .frame(width: CGFloat(swarm.total) * (K.swarmSquare + K.swarmGap) - K.swarmGap,
                   height: CGFloat(K.swarmRows) * (K.swarmSquare + K.swarmGap) - K.swarmGap)
        } else {
            HStack(spacing: 10) {
                ForEach(layout.chips) { NotchBandChip(project: $0) }
                // the user 12-04 order: blocked, idle, working, done — failed/stalled jobs sit with the blocked ones,
                // "done" pills come last, nearest the notch.
                ForEach(alerts.filter { $0.kind != .done }) { NotchBandAlertPill(alert: $0) }
                ForEach(Array(layout.left.prefix(layout.focusedAt))) { item($0) }
                if let p = layout.focused { NotchBandFocused(p: p) }
                ForEach(Array(layout.left.dropFirst(layout.focusedAt))) { item($0) }
                if layout.overflow > 0 { BandText("+\(layout.overflow)").font(K.smallFont).foregroundStyle(K.muted).fixedSize() }
                ForEach(alerts.filter { $0.kind == .done }) { NotchBandAlertPill(alert: $0) }
            }
        }
    }

    private func item(_ p: NotchBandProject) -> some View {
        HStack(spacing: 5) {
            NotchBandSquares(project: p)
            // Working names a step brighter than quiet ones (the user 12-03 review, item 2).
            BandText(p.name).font(K.smallFont).foregroundStyle(p.state == .working ? K.task : K.muted).fixedSize()
        }
    }
    static func itemWidth(_ p: NotchBandProject) -> CGFloat { 33 + 5 + K.width(p.name, K.smallNS) }
    static func plusWidth(_ n: Int) -> CGFloat { K.width("+\(n)", K.smallNS) }
}

/// The project you are in: last on the left (nearest the notch), brighter name, its task and progress.
struct NotchBandFocused: View {
    @Environment(\.notchBandRenderFilter) private var filter
    var p: NotchBandProject
    var body: some View {
        HStack(spacing: 7) {
            NotchBandSquares(project: p, size: K.focusSquare)
            // the user 12-07: same font as the other projects (no bold, no larger size) — "it's unnecessary".
            BandText(p.name).font(K.smallFont).foregroundStyle(K.header).fixedSize()
            // Round 5 (the user 12-03 picked "no words at all"): no task text and no n/m — just the name and, while the
            // session's task list has open work, a longer progress bar. (Was: Archie's prompt words, e.g. "Can you…".)
            if let d = p.done, let n = p.total, !p.taskIsDone {
                NotchBandProgress(done: d, total: n, active: p.active ?? 0, working: p.state == .working, w: K.focusBarWidth)
            }
        }
    }
    static func width(_ p: NotchBandProject) -> CGFloat {
        var w: CGFloat = 3 * K.focusSquare + 2 * K.squareGap + 7 + K.width(p.name, K.smallNS)
        if p.done != nil, p.total != nil, !p.taskIsDone { w += 7 + K.focusBarWidth }
        return w
    }
}

/// RIGHT strip: markets at the far right (the user 12-03 live: the current project moved to the left).
struct NotchBandRight: View {
    var layout: NotchBandLayout; var markets: [NotchBandMarket]; var alerts: [NotchBandAlert] = []; var call: NotchBandCall? = nil
    var load: NotchBandLoad? = nil
    var body: some View {
        // When a calendar pill and alerts crowd the right side, markets drop from the end (DOW first) rather than
        // anything being cut off at the edge (seen in the 12-03 crowding render with the load squares added).
        ViewThatFits(in: .horizontal) {
            row(markets)
            row(Array(markets.prefix(2)))
            row(Array(markets.prefix(1)))
            row([])
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
    private func row(_ m: [NotchBandMarket]) -> some View {
        HStack(spacing: 10) {
            if let call { NotchBandCallPill(call: call) }
            if !m.isEmpty { NotchBandMarkets(markets: m) }
            if let load { Spacer().frame(width: 6); NotchBandLoadSquares(load: load) }
            Spacer().frame(width: K.rightEdgeClearance - 10)
        }
        .fixedSize()
    }
}

/// CPU (top) and memory pressure (bottom): ten squares each, one per 10 %, lit in the load colour; no numbers.
struct NotchBandLoadSquares: View {
    @Environment(\.notchBandRenderFilter) private var filter
    var load: NotchBandLoad
    var body: some View {
        VStack(alignment: .leading, spacing: 3) { row("CPU", load.cpu); row("MEM", load.mem) }
    }
    private func row(_ name: String, _ v: Double) -> some View {
        let lit = NotchBandLoad.lit(v)
        return HStack(spacing: 5) {
            BandText(name).font(.system(size: 8.5, weight: .semibold)).foregroundStyle(K.marketName).frame(width: 24, alignment: .leading)
            HStack(spacing: 2) {
                ForEach(0..<10, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 1.5).fill(i < lit ? K.loadColor(v) : Color.white.opacity(0.10)).frame(width: 7, height: 7)
                }
            }.bandShape(filter)
        }
    }
}

/// Next-event countdown (ideas page, item 3; every timed event since 12-03): Archie blue; the dot pulses once the call has started.
struct NotchBandCallPill: View {
    @Environment(\.notchBandRenderFilter) private var filter
    @Environment(\.notchBandPaused) private var paused
    var call: NotchBandCall
    var body: some View {
        TimelineView(.periodic(from: .now, by: 20)) { ctx in          // the minute count only; 3 redraws a minute
            let label = call.label(now: ctx.date) ?? "Now"
            let started = label == "Now"
            HStack(spacing: 6) {
                // the user 12-07: no dot — the time and the event are enough.
                BandText(label).font(K.nameFont).foregroundStyle(K.callBlue).fixedSize()
                BandText(call.title).font(K.labelFont).foregroundStyle(K.task).lineLimit(1).truncationMode(.tail)
                    .frame(maxWidth: 160, alignment: .leading).fixedSize()
            }
            .padding(.horizontal, 8).frame(height: 22)
            .background(RoundedRectangle(cornerRadius: 6).fill(K.callBlue.opacity(started ? 0.18 : 0.10)).bandShape(filter))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(K.callBlue.opacity(0.5), lineWidth: 1).bandShape(filter))
        }
    }
}

/// A run alert from chain-guard (the user 12-03 review, item 6): green "done", red "stalled" / "failed" (red pulses).
struct NotchBandAlertPill: View {
    @Environment(\.notchBandRenderFilter) private var filter
    @Environment(\.notchBandFixedTime) private var fixed
    @Environment(\.notchBandPaused) private var paused
    var alert: NotchBandAlert
    var body: some View {
        let problem = alert.kind != .done
        let c: Color = problem ? K.alertRed : K.done
        HStack(spacing: 5) {
            if problem {
                Group {
                    if let fixed { Circle().fill(c).opacity(NotchBandMotion.pulse(fixed)) } else { NotchBandLivePulse(paused: paused, color: c) }
                }.frame(width: 6, height: 6).bandShape(filter)
            }
            // the user 12-04: on the LEFT with the model work, as short as possible — "Archie done".
            BandText(alert.name).font(K.smallFont).foregroundStyle(K.task).lineLimit(1).fixedSize()
            BandText(alert.kind == .done ? "done" : alert.kind == .stalled ? "stalled" : "failed").font(K.nameFont).foregroundStyle(c).fixedSize()
        }
        .padding(.horizontal, 7).frame(height: 22)
        .background(RoundedRectangle(cornerRadius: 6).fill(c.opacity(0.10)).bandShape(filter))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(c.opacity(0.45), lineWidth: 1).bandShape(filter))
    }
    static func width(_ a: NotchBandAlert) -> CGFloat {
        let word = a.kind == .done ? "done" : a.kind == .stalled ? "stalled" : "failed"
        return 14 + (a.kind == .done ? 0 : 11) + K.width(a.name, K.smallNS) + 5 + K.width(word, K.nameNS)
    }
}

/// The colour strip drawn in SwiftUI at a pinned phase (renders only; the live band uses NotchBandSwarmLayerView).
struct NotchBandSwarm: View {
    var t: Double; var cols: Int = K.swarmCols; var shown: Int = .max
    var body: some View {
        VStack(spacing: K.swarmGap) {
            ForEach(0..<K.swarmRows, id: \.self) { r in
                HStack(spacing: K.swarmGap) {
                    ForEach(0..<cols, id: \.self) { c in
                        let (o, s) = NotchBandMotion.swarm(r, c, t)
                        RoundedRectangle(cornerRadius: K.squareRadius).fill(K.swarmPalette[NotchBandMotion.swarmIndex(r, c)].opacity(c < shown ? o : 0))
                            .frame(width: K.swarmSquare, height: K.swarmSquare).scaleEffect(s)
                    }
                }
            }
        }
    }
}

/// One side of the band, sized to its auxiliary top area.
struct NotchBandStrip: View {
    enum Side { case left, right }
    var side: Side; var layout: NotchBandLayout; var markets: [NotchBandMarket]; var width: CGFloat
    var archieOff = false; var alerts: [NotchBandAlert] = []; var call: NotchBandCall? = nil; var load: NotchBandLoad? = nil
    /// Left side only: how far the notch surface reaches into this strip right now (see `idleColumns`).
    var notchReach: CGFloat = 0
    var body: some View {
        Group {
            switch side {
            case .left: NotchBandLeft(layout: layout, archieOff: archieOff, alerts: alerts,
                                      panelWidth: width, notchReach: notchReach)
            case .right: NotchBandRight(layout: layout, markets: markets, alerts: alerts, call: call, load: load)
            }
        }
        .frame(width: max(width - 2 * K.stripPadding, 0), height: K.bandHeight, alignment: .leading)
        .padding(.horizontal, K.stripPadding)
        .frame(width: width, height: K.bandHeight)
        .clipped()
    }
}

/// The whole band (renders only): left strip · notch · right strip, like the approved `Band`.
struct NotchBandFullView: View {
    var layout: NotchBandLayout; var markets: [NotchBandMarket]; var t: Double
    var stripWidth: CGFloat = 790; var notchWidth: CGFloat = 220
    var body: some View {
        HStack(spacing: 0) {
            NotchBandStrip(side: .left, layout: layout, markets: markets, width: stripWidth)
            UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10).fill(Color.black)
                .frame(width: notchWidth, height: K.bandHeight)
            NotchBandStrip(side: .right, layout: layout, markets: markets, width: stripWidth)
        }
        .frame(width: 2 * stripWidth + notchWidth, height: K.bandHeight)
        .background(Color.black)
        .environment(\.notchBandFixedTime, t)
    }
}

extension NotchBandLayout {
    /// Layout measured for a real left strip of `stripWidth` points.
    static func measured(projects: [NotchBandProject], focusSlug: String?, stripWidth: CGFloat,
                         alerts: [NotchBandAlert] = []) -> NotchBandLayout {
        make(projects: projects, focusSlug: focusSlug,
             available: stripWidth - 2 * NotchBandTokens.stripPadding - NotchBandTokens.notchClearance, spacing: 10,
             widthOf: NotchBandLeft.itemWidth, chipWidth: NotchBandChip.width, plusWidth: NotchBandLeft.plusWidth,
             focusedWidth: NotchBandFocused.width,
             reserved: alerts.reduce(0) { $0 + NotchBandAlertPill.width($1) + 10 })
    }
}
