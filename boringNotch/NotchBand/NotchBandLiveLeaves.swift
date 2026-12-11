// NotchBandLiveLeaves.swift — the live band's animated leaves as Core Animation layers.
// Measured (notchband-v1 report, L4 CPU): a TimelineView ticking even ONE three-square cluster inside a hosting panel
// cost 38–69 % of a core (every tick re-runs NSHostingView layout + display list), while a CALayer changed by a
// 15 fps timer cost ~0.1 %. So the live band keeps SwiftUI for everything static and moves only the animated leaves
// (quiet / needs-you squares, the pulse dot, the progress sweep) to layers driven by ONE shared clock: ≤ 15 fps,
// stopped whenever the band is hidden. The renders use the SwiftUI twins (NotchBandSquares etc.) with the same math
// (`NotchBandMotion`), and ReviewBandRenderer proves the two paths draw the same pixels.
import AppKit
import SwiftUI

/// The animation math, shared by the SwiftUI (render) path and the layer (live) path. Period 1 s, t ∈ [0, 1).
enum NotchBandMotion {
    static func twinkle(_ name: String, _ i: Int, _ t: Double) -> Double {
        0.62 + 0.38 * (0.5 + 0.5 * sin((t + Double(i) * 0.37 + Double(name.count) * 0.11) * 2 * .pi))
    }
    static func pulse(_ t: Double) -> Double { 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 2 * .pi)) }
    /// (opacity, scale) of square `i` of a project.
    static func square(_ p: NotchBandProject, _ i: Int, _ t: Double) -> (Double, Double) {
        switch p.state {
        // Idle: its own mix, a visible gentle twinkle (the user 12-04: idle looked static at 0.45–0.65).
        case .quiet: let w = twinkle(p.name, i, t); return (0.35 + 0.55 * w, 0.88 + 0.12 * w)
        case .needsYou: return (pulse(t), 1)
        // Just finished (green for 20 min): a slow breath, so it never reads as frozen.
        case .done: return (0.6 + 0.35 * (0.5 + 0.5 * sin((t + Double(i) * 0.12) * 2 * .pi)), 1)
        // Working: full-brightness orange (the dimming shimmer read as brown on black — the user 12-03 review, item 1);
        // the movement is a white glint that runs across the three squares (`glint`).
        case .working: return (1, 1)
        }
    }
    /// Colour of square `i` (round 5): pink needs-you, green done, orange working (the user 12-03 22:3x: "working rows should
    /// still be orange" — the running colour dance was taken back out), idle = the project's own mix.
    static func squareColor(_ p: NotchBandProject, _ i: Int, step: Int) -> Color {
        switch p.state {
        case .needsYou: return NotchBandTokens.needsYou
        case .done: return NotchBandTokens.done
        case .working: return NotchBandTokens.working
        case .quiet: return NotchBandTokens.mixColor(p.name, i)
        }
    }
    static func danceStep(_ absolute: TimeInterval) -> Int { Int((absolute * 4).rounded(.down)) }
    /// White glint over working square `i`: a soft highlight that crosses the three squares in the first 60 % of
    /// each second, then rests (like the peek's moving highlight). 0…0.6 opacity.
    static func glint(_ i: Int, _ t: Double) -> Double {
        let pos = t / 0.6 * 4 - 0.5                     // −0.5 … 3.5 across the cluster, then off the end
        return max(0, 1 - abs(pos - Double(i)) / 0.9) * 0.6
    }
    /// The Archie colour strip (idle): every square twinkles on its own phase (opacity 0.45–1, scale 0.8–1).
    static func swarm(_ row: Int, _ col: Int, _ t: Double) -> (Double, Double) {
        // the user 12-05: "the squares look a little too uniform due to the repeating color patterns" — each square gets its
        // own hashed phase, and some twinkle twice per cycle (whole multiples, so the 1 s loop never jumps).
        let h = mix(row &* 1_000 &+ col)
        let phase = Double(h % 997) / 997.0, speed = Double(1 + (h >> 10) % 2)
        let w = 0.5 + 0.5 * sin((t * speed + phase) * 2 * .pi)
        return (0.45 + 0.55 * w, 0.8 + 0.2 * w)
    }
    /// A stable integer hash (splitmix64 finaliser) for per-square randomness.
    static func mix(_ x: Int) -> Int {
        var z = UInt64(bitPattern: Int64(x)) &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Int(truncatingIfNeeded: (z ^ (z >> 31)) & 0x7FFF_FFFF)
    }
    /// Swarm colour of a square: Archie's full idle palette (DesignTokens.swarmPalette), picked by a stable hash.
    /// Shuffled colours along the row (12-05: the old formula cycled the 6 colours in the same order every 6 squares):
    /// each square steps a hashed 1–5 places from its left neighbour, so neighbours never match and no order repeats.
    static func swarmIndex(_ row: Int, _ col: Int) -> Int {
        var idx = mix(row &* 7_919) % 6
        if col > 0 { for c in 1...col { idx = (idx + 1 + mix(row &* 1_000 &+ c) % 5) % 6 } }
        return idx
    }
    /// Sweep band width and x offset of the working line.
    static func sweep(width: CGFloat, _ t: Double) -> (band: CGFloat, x: CGFloat) {
        let band = max(8, width * 0.35)
        return (band, (width + band) * CGFloat(t) - band)
    }
    /// The approved WorkingLine masks its band with a `width`-wide capsule centred on the band's UN-offset frame
    /// (x ∈ [band/2 − width/2, band/2 + width/2]; measured: the sweep ends at 15.5 pt of a 23 pt bar), then clips the
    /// whole line to a plain rectangle [0, width]. The live layers reproduce both clips so they match the approved look.
    static func sweepMaskX(width: CGFloat) -> CGFloat { max(8, width * 0.35) / 2 - width / 2 }
}

/// One timer for every live leaf; runs only while at least one unpaused leaf is attached.
@MainActor
final class NotchBandClock {
    static let shared = NotchBandClock()
    private var leaves = NSHashTable<NotchBandLeafView>.weakObjects()
    private var timer: DispatchSourceTimer?
    private(set) var ticks = 0

    func attach(_ leaf: NotchBandLeafView) { leaves.add(leaf); leaf.apply(now()); update() }
    func detach(_ leaf: NotchBandLeafView) { leaves.remove(leaf); update() }

    private func now() -> Double { (Date().timeIntervalSinceReferenceDate / NotchBandTokens.motionPeriod).truncatingRemainder(dividingBy: 1) }

    private func update() {
        if leaves.allObjects.isEmpty {
            timer?.cancel(); timer = nil
        } else if timer == nil {
            // A main-queue dispatch timer with a 2 ms leeway: NSTimer at 1/15 s was measured firing at only 7.5 Hz
            // (coalesced), dispatch keeps the requested 15 Hz.
            let t = DispatchSource.makeTimerSource(queue: .main)
            t.schedule(deadline: .now(), repeating: NotchBandTokens.frameInterval, leeway: .milliseconds(2))
            t.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.tick() } }
            t.resume()
            timer = t
        }
    }

    private(set) var busySeconds: Double = 0
    private(set) var maxTick: Double = 0
    private(set) var slowTicks = 0
    private func tick() {
        let start = CACurrentMediaTime()
        ticks += 1
        let t = now()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for leaf in leaves.allObjects { leaf.apply(t) }
        CATransaction.commit()
        let d = CACurrentMediaTime() - start
        busySeconds += d; maxTick = max(maxTick, d); if d > 0.005 { slowTicks += 1 }
    }
}

/// A layer-backed leaf. Subclasses build their layers once and set only opacity / transform / position per tick.
class NotchBandLeafView: NSView {
    override var isFlipped: Bool { true }
    override init(frame: NSRect) { super.init(frame: frame); wantsLayer = true; layer?.masksToBounds = false }
    required init?(coder: NSCoder) { fatalError() }
    func apply(_ t: Double) {}
    var paused = true {
        didSet {
            guard paused != oldValue else { return }
            if paused { NotchBandClock.shared.detach(self) } else { NotchBandClock.shared.attach(self) }
        }
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { NotchBandClock.shared.detach(self) } else if !paused { NotchBandClock.shared.attach(self) }
    }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

final class NotchBandSquaresLayerView: NotchBandLeafView {
    var project: NotchBandProject { didSet { if project != oldValue { rebuild() } } }
    let size: CGFloat
    private var squares: [CALayer] = []
    private var glints: [CALayer] = []
    init(project: NotchBandProject, size: CGFloat) {
        self.project = project; self.size = size
        super.init(frame: .zero)
        rebuild()
    }
    required init?(coder: NSCoder) { fatalError() }
    private func rebuild() {
        lastStep = Int.min
        squares.forEach { $0.removeFromSuperlayer() }
        glints.forEach { $0.removeFromSuperlayer() }
        squares = (0..<NotchBandTokens.squares).map { i in
            let l = CALayer()
            l.backgroundColor = NSColor(NotchBandMotion.squareColor(project, i, step: 0)).cgColor
            l.cornerRadius = NotchBandTokens.squareRadius
            l.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            l.position = CGPoint(x: CGFloat(i) * (size + NotchBandTokens.squareGap) + size / 2, y: size / 2)
            layer?.addSublayer(l)
            return l
        }
        glints = (0..<NotchBandTokens.squares).map { i in
            let g = CALayer()
            g.backgroundColor = NSColor.white.cgColor
            g.cornerRadius = NotchBandTokens.squareRadius
            g.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            g.position = squares[i].position
            g.opacity = 0
            layer?.addSublayer(g)
            return g
        }
        apply((Date().timeIntervalSinceReferenceDate / NotchBandTokens.motionPeriod).truncatingRemainder(dividingBy: 1))
    }
    private var lastStep = Int.min
    override func apply(_ t: Double) {
        let step = project.state == .working ? NotchBandMotion.danceStep(Date().timeIntervalSinceReferenceDate) : 0
        let recolour = step != lastStep; lastStep = step
        for (i, l) in squares.enumerated() {
            if recolour { l.backgroundColor = NSColor(NotchBandMotion.squareColor(project, i, step: step)).cgColor }
            let (o, s) = NotchBandMotion.square(project, i, t)
            l.opacity = Float(o)
            l.setAffineTransform(CGAffineTransform(scaleX: s, y: s))
            glints[i].opacity = project.state == .working ? Float(NotchBandMotion.glint(i, t)) : 0
        }
    }
}

final class NotchBandPulseLayerView: NotchBandLeafView {
    private let dot = CALayer()
    var color: Color = NotchBandTokens.needsYou { didSet { dot.backgroundColor = NSColor(color).cgColor } }
    override init(frame: NSRect) {
        super.init(frame: frame)
        dot.backgroundColor = NSColor(NotchBandTokens.needsYou).cgColor
        dot.frame = CGRect(x: 0, y: 0, width: 6, height: 6)
        dot.cornerRadius = 3
        layer?.addSublayer(dot)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func apply(_ t: Double) { dot.opacity = Float(NotchBandMotion.pulse(t)) }
}

final class NotchBandSweepLayerView: NotchBandLeafView {
    var width: CGFloat { didSet { if width != oldValue { layout() } } }
    private let track = CALayer(), outer = CALayer(), clip = CALayer(), band = CAGradientLayer()
    init(width: CGFloat) {
        self.width = width
        super.init(frame: .zero)
        track.backgroundColor = NSColor.white.withAlphaComponent(0.12).cgColor
        track.cornerRadius = 1
        band.colors = [NSColor.white.withAlphaComponent(0).cgColor, NSColor.white.withAlphaComponent(0.95).cgColor, NSColor.white.withAlphaComponent(0).cgColor]
        band.startPoint = CGPoint(x: 0, y: 0.5); band.endPoint = CGPoint(x: 1, y: 0.5)
        clip.masksToBounds = true
        clip.cornerRadius = 1
        clip.addSublayer(band)
        outer.masksToBounds = true
        outer.addSublayer(clip)
        layer?.addSublayer(track)
        layer?.addSublayer(outer)
        layer?.opacity = 0.9
        layout()
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layout() {
        super.layout()
        track.frame = CGRect(x: 0, y: 0, width: width, height: 2)
        outer.frame = CGRect(x: 0, y: 0, width: width, height: 2)
        clip.frame = CGRect(x: NotchBandMotion.sweepMaskX(width: width), y: 0, width: width, height: 2)
        apply((Date().timeIntervalSinceReferenceDate / NotchBandTokens.motionPeriod).truncatingRemainder(dividingBy: 1))
    }
    override func apply(_ t: Double) {
        let s = NotchBandMotion.sweep(width: width, t)
        band.frame = CGRect(x: s.x - clip.frame.minX, y: 0, width: s.band, height: 2)
    }
}

/// The Archie colour strip as layers: `rows` × `cols` squares, one clock.
final class NotchBandSwarmLayerView: NotchBandLeafView {
    let rows: Int, cols: Int, size: CGFloat, gap: CGFloat
    private var cells: [(CALayer, Int, Int)] = []
    /// Columns from this index on are hidden: the notch surface is over them (the user 12-12, strip runs to the notch).
    /// The edge eases over about 0.2 s on the shared clock; a paused strip snaps.
    var shownCols: Int { didSet { if shownCols != oldValue && paused { fade = (0..<cols).map { $0 < shownCols ? 1 : 0 }; apply(lastT) } } }
    private var fade: [Float]
    private var lastT: Double = 0
    init(rows: Int, cols: Int, shown: Int, size: CGFloat, gap: CGFloat) {
        self.rows = rows; self.cols = cols; self.size = size; self.gap = gap
        self.shownCols = shown; self.fade = (0..<cols).map { $0 < shown ? 1 : 0 }
        super.init(frame: .zero)
        for r in 0..<rows { for c in 0..<cols {
            let l = CALayer()
            l.backgroundColor = NSColor(NotchBandTokens.swarmPalette[NotchBandMotion.swarmIndex(r, c)]).cgColor
            l.cornerRadius = NotchBandTokens.squareRadius
            l.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            l.position = CGPoint(x: CGFloat(c) * (size + gap) + size / 2, y: CGFloat(r) * (size + gap) + size / 2)
            layer?.addSublayer(l); cells.append((l, r, c))
        } }
        apply((Date().timeIntervalSinceReferenceDate / NotchBandTokens.motionPeriod).truncatingRemainder(dividingBy: 1))
    }
    required init?(coder: NSCoder) { fatalError() }
    override func apply(_ t: Double) {
        lastT = t
        for c in 0..<cols {
            let goal: Float = c < shownCols ? 1 : 0
            if fade[c] != goal { fade[c] += (goal - fade[c]) * 0.5; if abs(goal - fade[c]) < 0.03 { fade[c] = goal } }
        }
        for (l, r, c) in cells {
            let (o, s) = NotchBandMotion.swarm(r, c, t)
            l.opacity = Float(o) * fade[c]; l.setAffineTransform(CGAffineTransform(scaleX: s, y: s))
        }
    }
}

/// One green streak along the band's bottom edge when a job finishes (ideas page, item 2; the user 12-07: "instead of that
/// light, at the bottom border … a straight streak, a line run across"). Core Animation runs it by itself
/// (no clock); each panel offsets its part by where it sits on the bar, so the light crosses the notch gap smoothly.
final class NotchBandSweepView: NSView {
    private let light = CAGradientLayer()
    var panelX: CGFloat = 0
    static let lightWidth: CGFloat = 360, barWidth: CGFloat = 1800, duration: CFTimeInterval = 0.8, lineHeight: CGFloat = 2
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true; layer?.masksToBounds = true
        let g = NSColor(NotchBandTokens.done)
        // A comet: tail fades in from the left, bright head on the right, soft green glow around the line.
        light.colors = [g.withAlphaComponent(0).cgColor, g.withAlphaComponent(0.55).cgColor, g.withAlphaComponent(1).cgColor]
        light.locations = [0, 0.75, 1]
        light.shadowColor = g.cgColor; light.shadowRadius = 3; light.shadowOpacity = 0.9; light.shadowOffset = .zero
        light.startPoint = CGPoint(x: 0, y: 0.5); light.endPoint = CGPoint(x: 1, y: 0.5)
        light.opacity = 0
        layer?.addSublayer(light)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    func run() {
        let w = Self.lightWidth
        light.frame = CGRect(x: -w, y: 0, width: w, height: Self.lineHeight)   // y 0 = bottom edge (unflipped view)
        let travel = Self.barWidth + w
        // Global x of the light's left edge goes −w → barWidth; this panel shows it shifted by its own x.
        let a = CABasicAnimation(keyPath: "position.x")
        a.fromValue = -w - panelX + w / 2
        a.toValue = travel - w - panelX + w / 2
        a.duration = Self.duration
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        let o = CAKeyframeAnimation(keyPath: "opacity")
        o.values = [1, 1, 0]; o.keyTimes = [0, 0.9, 1]; o.duration = Self.duration
        light.add(a, forKey: "sweep"); light.add(o, forKey: "fade")
    }
}

struct NotchBandSweepOverlay: NSViewRepresentable {
    var token: Int; var panelX: CGFloat; var width: CGFloat; var height: CGFloat
    final class Coordinator { var last: Int? }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeNSView(context: Context) -> NotchBandSweepView { let v = NotchBandSweepView(frame: CGRect(x: 0, y: 0, width: width, height: height)); v.panelX = panelX; return v }
    func updateNSView(_ v: NotchBandSweepView, context: Context) {
        v.panelX = panelX
        if let last = context.coordinator.last, token != last { v.run() }
        context.coordinator.last = token
    }
}

/// Pink light along the notch's lower edge while something needs you (ideas page, item 1). Breathes on the shared clock.
final class NotchBandGlowView: NotchBandLeafView {
    private let glow = CAShapeLayer(), line = CAShapeLayer()
    let notch: CGRect          // in this view's (flipped) coordinates
    init(frame: NSRect, notch: CGRect) {
        self.notch = notch
        super.init(frame: frame)
        let path = CGMutablePath()
        let r: CGFloat = 10
        path.move(to: CGPoint(x: notch.minX, y: notch.minY))
        path.addLine(to: CGPoint(x: notch.minX, y: notch.maxY - r))
        path.addQuadCurve(to: CGPoint(x: notch.minX + r, y: notch.maxY), control: CGPoint(x: notch.minX, y: notch.maxY))
        path.addLine(to: CGPoint(x: notch.maxX - r, y: notch.maxY))
        path.addQuadCurve(to: CGPoint(x: notch.maxX, y: notch.maxY - r), control: CGPoint(x: notch.maxX, y: notch.maxY))
        path.addLine(to: CGPoint(x: notch.maxX, y: notch.minY))
        let pink = NSColor(NotchBandTokens.needsYou).cgColor
        for (l, w, blur, alpha) in [(glow, CGFloat(6), CGFloat(10), Float(0.9)), (line, CGFloat(2), CGFloat(2), Float(0.6))] {
            l.path = path; l.fillColor = nil; l.strokeColor = pink; l.lineWidth = w
            l.shadowColor = pink; l.shadowRadius = blur; l.shadowOpacity = alpha; l.shadowOffset = .zero
            layer?.addSublayer(l)
        }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func apply(_ t: Double) {
        let b = Float(0.55 + 0.45 * (0.5 + 0.5 * sin(t * 2 * .pi)))
        glow.opacity = 0.9 * b; line.opacity = 0.6 * b
    }
}

// MARK: SwiftUI wrappers (live path only)

struct NotchBandLiveSquares: NSViewRepresentable {
    var project: NotchBandProject; var size: CGFloat; var paused: Bool
    func makeNSView(context: Context) -> NotchBandSquaresLayerView { NotchBandSquaresLayerView(project: project, size: size) }
    func updateNSView(_ v: NotchBandSquaresLayerView, context: Context) {
        v.project = project
        v.paused = paused
    }
    static func dismantleNSView(_ v: NotchBandSquaresLayerView, coordinator: ()) { v.paused = true }
}

struct NotchBandLiveSwarm: NSViewRepresentable {
    var rows: Int; var cols: Int; var shown: Int; var size: CGFloat; var gap: CGFloat; var paused: Bool
    func makeNSView(context: Context) -> NotchBandSwarmLayerView { NotchBandSwarmLayerView(rows: rows, cols: cols, shown: shown, size: size, gap: gap) }
    func updateNSView(_ v: NotchBandSwarmLayerView, context: Context) { v.shownCols = shown; v.paused = paused }
    static func dismantleNSView(_ v: NotchBandSwarmLayerView, coordinator: ()) { v.paused = true }
}

struct NotchBandLivePulse: NSViewRepresentable {
    var paused: Bool; var color: Color = NotchBandTokens.needsYou
    func makeNSView(context: Context) -> NotchBandPulseLayerView { NotchBandPulseLayerView(frame: .zero) }
    func updateNSView(_ v: NotchBandPulseLayerView, context: Context) { v.color = color; v.paused = paused }
    static func dismantleNSView(_ v: NotchBandPulseLayerView, coordinator: ()) { v.paused = true }
}

struct NotchBandLiveSweep: NSViewRepresentable {
    var width: CGFloat; var paused: Bool
    func makeNSView(context: Context) -> NotchBandSweepLayerView { NotchBandSweepLayerView(width: width) }
    func updateNSView(_ v: NotchBandSweepLayerView, context: Context) { v.width = width; v.paused = paused }
    static func dismantleNSView(_ v: NotchBandSweepLayerView, coordinator: ()) { v.paused = true }
}
