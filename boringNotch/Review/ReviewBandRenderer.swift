// ReviewBandRenderer.swift — notchband-v1 L4: renders the full-screen band from the worktree fixture, offscreen.
//   boringNotch --render-review <outdir> --band [--approved <dir with r4-mode2-f<k>.png>]
//       8 frames band-f<k>.png (1800 × 38 pt at 2x), the pixel gates (gates.txt) and, with --approved, side-by-side
//       compare-f<k>.png / compare-zoomL.png / compare-zoomR.png (approved on top, ours below).
//   boringNotch --render-review <outdir> --band-cpu <seconds>
//       CPU harness: the real panel view (TimelineView, ≤ 15 fps) in two panels placed far off every screen, fed the
//       fixture, for <seconds>; prints the tick count so the run proves the band really animated.
import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum ReviewBandRenderer {
    static let size = CGSize(width: 1800, height: 38)

    static func fixtureLayout() throws -> (NotchBandLayout, [NotchBandProject], String?, [NotchBandMarket]) {
        let snapshot = try JSONDecoder().decode(NotchBandSnapshot.self, from: Data(NotchBandFixtures.render.utf8))
        let projects = NotchBandMapping.projects(from: snapshot, fileDate: nil, now: NotchBandFixtures.now).projects
        let tracker = NotchBandFocusTracker { NotchBandFixtures.transcriptDates[$0] }
        let focus = tracker.focus(snapshot: snapshot, projects: projects, now: NotchBandFixtures.now)
        let markets = NotchBandFixtures.markets.map { NotchBandMarket(short: $0.short, change: $0.change, series: $0.series) }
        return (NotchBandLayout.measured(projects: projects, focusSlug: focus, stripWidth: 790), projects, focus, markets)
    }

    static func run(arguments: [String]) -> Never {
        do {
            guard let flag = arguments.firstIndex(of: "--render-review"), flag + 1 < arguments.count else {
                throw ReviewError.invalid("Usage: boringNotch --render-review <outdir> --band")
            }
            NSApplication.shared.setActivationPolicy(.prohibited)
            let out = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            if let i = arguments.firstIndex(of: "--band-cpu"), i + 1 < arguments.count, let seconds = Double(arguments[i + 1]) {
                try cpuHarness(seconds: seconds)
            } else {
                let approved = arguments.firstIndex(of: "--approved").flatMap { $0 + 1 < arguments.count ? URL(fileURLWithPath: arguments[$0 + 1]) : nil }
                try render(out: out, approved: approved)
            }
            exit(0)
        } catch {
            fputs("Band render failed: \(error)\n", stderr)
            exit(1)
        }
    }

    // MARK: frames + gates

    private static func image(_ layout: NotchBandLayout, _ markets: [NotchBandMarket], t: Double,
                              filter: NotchBandRenderFilter = NotchBandRenderFilter()) throws -> CGImage {
        let view = NotchBandFullView(layout: layout, markets: markets, t: t)
            .environment(\.notchBandRenderFilter, filter)
            .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
        renderer.scale = 2
        guard let cg = renderer.cgImage, cg.width == Int(size.width * 2), cg.height == Int(size.height * 2) else {
            throw ReviewError.invalid("band render failed at t=\(t)")
        }
        return cg
    }

    /// RGBA8 pixels, premultiplied, sRGB.
    private static func pixels(_ cg: CGImage) -> [UInt8] {
        var buf = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let ctx = CGContext(data: &buf, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return buf
    }

    private static func write(_ cg: CGImage, _ url: URL) throws {
        guard let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw ReviewError.invalid("cannot write \(url.path)")
        }
        CGImageDestinationAddImage(d, cg, nil)
        guard CGImageDestinationFinalize(d) else { throw ReviewError.invalid("cannot finalize \(url.path)") }
    }

    private static func load(_ url: URL) throws -> CGImage {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            throw ReviewError.invalid("cannot read \(url.path)")
        }
        return cg
    }

    private static func render(out: URL, approved: URL?) throws {
        let (layout, projects, focus, markets) = try fixtureLayout()
        var lines: [String] = []
        lines.append("FIXTURE projects=\(projects.map { "\($0.slug):\($0.state)" }.joined(separator: ",")) focus=\(focus ?? "nil")")
        lines.append("LAYOUT focused=\(layout.focused?.name ?? "nil") chip=\(layout.chip?.name ?? "nil") left=\(layout.left.map(\.name)) overflow=\(layout.overflow)")
        var full: [[UInt8]] = [], frames: [CGImage] = []
        var textMask: [Bool] = [], quietMask: [Bool] = [], needsMask: [Bool] = []
        func accumulate(_ mask: inout [Bool], _ px: [UInt8]) {
            if mask.isEmpty { mask = [Bool](repeating: false, count: px.count / 4) }
            for i in 0..<mask.count where px[i * 4] > 8 || px[i * 4 + 1] > 8 || px[i * 4 + 2] > 8 { mask[i] = true }
        }
        // Warm-up: SwiftUI settles its layer caching after its first renders (before that, the chip composites ±1 LSB
        // differently); four discarded passes make every compared frame use the same path.
        for w in 0..<4 { _ = try image(layout, markets, t: Double(w) / 8) }
        for f in 0..<8 {
            let t = Double(f) / 8
            let cg = try image(layout, markets, t: t)
            try write(cg, out.appendingPathComponent("band-f\(f).png"))
            frames.append(cg); full.append(pixels(cg))
        }
        // Masks after every full frame, so a masked pass never sits between two frames being compared.
        for f in 0..<8 {
            let t = Double(f) / 8
            // The bitmap is black, so a pixel is "covered" when it is not black in the masked render.
            accumulate(&textMask, pixels(try image(layout, markets, t: t, filter: NotchBandRenderFilter(text: true, shapes: false))))
            accumulate(&quietMask, pixels(try image(layout, markets, t: t, filter: NotchBandRenderFilter(text: false, shapes: true, squareStates: [.quiet]))))
            accumulate(&needsMask, pixels(try image(layout, markets, t: t, filter: NotchBandRenderFilter(text: false, shapes: true, squareStates: [.needsYou]))))
        }
        func bbox(_ idx: Set<Int>) -> String {
            guard !idx.isEmpty else { return "none" }
            let xs = idx.map { $0 % 3600 }, ys = idx.map { $0 / 3600 }
            return "px x \(xs.min()!)…\(xs.max()!) y \(ys.min()!)…\(ys.max()!)"
        }
        func changed(_ mask: [Bool]) -> (pixels: Int, covered: Int, perFrame: [Int], box: String) {
            var any = Set<Int>(), per: [Int] = [], maxDelta = 0
            for f in 1..<8 {
                var n = 0
                for i in 0..<mask.count where mask[i] {
                    let o = i * 4
                    if full[f][o] != full[0][o] || full[f][o + 1] != full[0][o + 1] || full[f][o + 2] != full[0][o + 2] {
                        n += 1; any.insert(i)
                        for c in 0..<3 { maxDelta = max(maxDelta, abs(Int(full[f][o + c]) - Int(full[0][o + c]))) }
                    }
                }
                per.append(n)
            }
            return (any.count, mask.filter { $0 }.count, per, bbox(any) + " max channel delta \(maxDelta)")
        }
        /// Changed pixels between consecutive frames (f(k-1) → fk, and f7 → f0 closing the loop).
        func consecutive(_ mask: [Bool]) -> [Int] {
            (0..<8).map { k in
                let a = full[(k + 7) % 8], b = full[k]
                var n = 0
                for i in 0..<mask.count where mask[i] {
                    let o = i * 4
                    if a[o] != b[o] || a[o + 1] != b[o + 1] || a[o + 2] != b[o + 2] { n += 1 }
                }
                return n
            }
        }
        let text = changed(textMask), quiet = changed(quietMask), needs = changed(needsMask)
        let cText = consecutive(textMask), cQuiet = consecutive(quietMask), cNeeds = consecutive(needsMask)
        lines.append("GATE frame_to_frame text=\(cText) quiet_squares=\(cQuiet) needs_you_squares=\(cNeeds) → \(cText.allSatisfy { $0 == 0 } && cQuiet.allSatisfy { $0 > 0 } && cNeeds.allSatisfy { $0 > 0 } ? "PASS (text all 0, squares all > 0)" : "FAIL")")
        lines.append("GATE text_pixels_changed=\(text.pixels) of \(text.covered) covered; per frame vs f0 \(text.perFrame) [\(text.box)] → \(text.pixels == 0 ? "PASS (= 0)" : "FAIL")")
        lines.append("GATE quiet_square_pixels_changed=\(quiet.pixels) of \(quiet.covered); per frame vs f0 \(quiet.perFrame) → \(quiet.pixels > 0 && quiet.perFrame.allSatisfy { $0 > 0 } ? "PASS (> 0)" : "FAIL")")
        lines.append("GATE needs_you_square_pixels_changed=\(needs.pixels) of \(needs.covered); per frame vs f0 \(needs.perFrame) → \(needs.pixels > 0 ? "PASS (> 0)" : "FAIL")")
        lines.append(contentsOf: try liveParity(projects))
        if let approved {
            for f in 0..<8 {
                let a = try load(approved.appendingPathComponent("r4-mode2-f\(f).png"))
                try write(try stack(a, frames[f]), out.appendingPathComponent("compare-f\(f).png"))
            }
            let a0 = try load(approved.appendingPathComponent("r4-mode2-f0.png"))
            let half = CGRect(x: 0, y: 0, width: 1800, height: 76)
            try write(try stack(a0.cropping(to: half)!, frames[0].cropping(to: half)!), out.appendingPathComponent("compare-zoomL.png"))
            let right = CGRect(x: 1800, y: 0, width: 1800, height: 76)
            try write(try stack(a0.cropping(to: right)!, frames[0].cropping(to: right)!), out.appendingPathComponent("compare-zoomR.png"))
            lines.append("COMPARE approved=\(approved.path) size_approved=\(a0.width)x\(a0.height) size_ours=\(frames[0].width)x\(frames[0].height)")
        }
        let report = lines.joined(separator: "\n") + "\n"
        try report.write(to: out.appendingPathComponent("gates.txt"), atomically: true, encoding: .utf8)
        print(report, terminator: "")
        print("RENDER band frames=8 scale=2 size=\(Int(size.width))x\(Int(size.height))pt windows_visible=\(NSApplication.shared.windows.filter(\.isVisible).count)")
    }

    /// The live band draws its animated leaves as CALayers (NotchBandLiveLeaves.swift); these frames come from the
    /// SwiftUI twins. Draw both at the same 8 phases, 2x, on black, and compare pixels.
    private static func liveParity(_ projects: [NotchBandProject]) throws -> [String] {
        func swiftUI<V: View>(_ v: V, _ size: CGSize, _ t: Double) throws -> [UInt8] {
            let r = ImageRenderer(content: v.environment(\.notchBandFixedTime, t).frame(width: size.width, height: size.height, alignment: .topLeading).background(Color.black))
            r.scale = 2
            guard let cg = r.cgImage else { throw ReviewError.invalid("parity render failed") }
            return pixels(cg)
        }
        func layer(_ view: NotchBandLeafView, _ size: CGSize, _ t: Double) -> [UInt8] {
            view.frame = CGRect(origin: .zero, size: size)
            view.layout()
            view.apply(t)
            let w = Int(size.width * 2), h = Int(size.height * 2)
            var buf = [UInt8](repeating: 0, count: w * h * 4)
            let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.setFillColor(CGColor(gray: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            // CGContext rows run bottom-up in memory order here; flip so row 0 is the top, like the CGImage pixels.
            ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 2, y: -2)
            view.layer!.render(in: ctx)
            // `pixels(_:)` returns top row first; this buffer is top row first after the flip only if we read it
            // back through an image, so do that for an identical memory layout.
            let img = ctx.makeImage()!
            return pixels(img)
        }
        func compare(_ a: [UInt8], _ b: [UInt8]) -> (Int, Int) {
            var maxD = 0, n = 0
            for i in stride(from: 0, to: min(a.count, b.count), by: 4) {
                var d = 0
                for c in 0..<3 { d = max(d, abs(Int(a[i + c]) - Int(b[i + c]))) }
                if d > 0 { n += 1 }
                maxD = max(maxD, d)
            }
            return (maxD, n)
        }
        var out: [String] = []
        var worst = 0
        for p in projects where p.state == .quiet || p.state == .needsYou {
            let size = CGSize(width: 33, height: 9)
            var row: [String] = []
            for f in 0..<8 {
                let t = Double(f) / 8
                let (d, n) = compare(try swiftUI(NotchBandSquares(project: p), size, t), layer(NotchBandSquaresLayerView(project: p, size: 9), size, t))
                worst = max(worst, d); row.append("\(d)/\(n)")
            }
            out.append("PARITY squares \(p.name) (\(p.state)) max-channel-delta/pixels-differing per frame: \(row.joined(separator: " "))")
        }
        var dots: [String] = [], sweeps: [String] = []
        for f in 0..<8 {
            let t = Double(f) / 8
            let dotSize = CGSize(width: 6, height: 6)
            let (d1, n1) = compare(try swiftUI(Circle().fill(NotchBandTokens.needsYou).opacity(NotchBandMotion.pulse(t)), dotSize, t),
                                   layer(NotchBandPulseLayerView(frame: .zero), dotSize, t))
            let sweepSize = CGSize(width: 23, height: 2)
            let (d2, n2) = compare(try swiftUI(NotchBandWorkingLine(t: t, width: 23).opacity(0.9), sweepSize, t),
                                   layer(NotchBandSweepLayerView(width: 23), sweepSize, t))
            if let dir = ProcessInfo.processInfo.environment["NOTCHBAND_PARITY_DUMP"] {
                func dump(_ px: [UInt8], _ name: String) throws {
                    let w = 46, h = 4
                    var copy = px
                    let ctx = CGContext(data: &copy, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                    try write(ctx.makeImage()!, URL(fileURLWithPath: dir).appendingPathComponent("\(name)-f\(f).png"))
                }
                let sw = try swiftUI(NotchBandWorkingLine(t: t, width: 23).opacity(0.9), sweepSize, t)
                let ly = layer(NotchBandSweepLayerView(width: 23), sweepSize, t)
                try dump(sw, "sweep-swiftui")
                try dump(layer(NotchBandSweepLayerView(width: 23), sweepSize, t), "sweep-layer")
            }
            worst = max(worst, d1, d2); dots.append("\(d1)/\(n1)"); sweeps.append("\(d2)/\(n2)")
        }
        out.append("PARITY pulse-dot per frame: \(dots.joined(separator: " "))")
        out.append("PARITY progress-sweep per frame: \(sweeps.joined(separator: " "))")
        out.append("GATE live_layer_vs_render_max_channel_delta=\(worst) → \(worst <= 32 ? "PASS (≤ 32/255: edge anti-aliasing / gradient rounding only)" : "FAIL")")
        return out
    }

    /// Approved on top, ours below, 12 px grey rule between.
    private static func stack(_ top: CGImage, _ bottom: CGImage) throws -> CGImage {
        let w = max(top.width, bottom.width), h = top.height + 12 + bottom.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw ReviewError.invalid("compose failed")
        }
        ctx.setFillColor(CGColor(gray: 0.35, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(bottom, in: CGRect(x: 0, y: 0, width: bottom.width, height: bottom.height))
        ctx.draw(top, in: CGRect(x: 0, y: bottom.height + 12, width: top.width, height: top.height))
        guard let cg = ctx.makeImage() else { throw ReviewError.invalid("compose failed") }
        return cg
    }

    // MARK: CPU harness

    private static func cpuHarness(seconds: Double) throws {
        let (_, projects, focus, markets) = try fixtureLayout()
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("notchband-harness-missing.json")
        let store = NotchBandStore(snapshotURL: tmp, transcriptRoot: tmp)
        store.projects = projects; store.focusSlug = focus; store.markets = markets
        // NOTCHBAND_HARNESS_PAUSED=1 → the same panels with the clock paused (the baseline control).
        store.visible = ProcessInfo.processInfo.environment["NOTCHBAND_HARNESS_PAUSED"] == nil
                var panels: [NotchBandPanel] = []
        // Far below-left of every screen: ordered (so the display link runs) but never on a display.
        let env = ProcessInfo.processInfo.environment
        if env["NOTCHBAND_HARNESS_ACCESSORY"] != nil { NSApplication.shared.setActivationPolicy(.accessory) }
        for (i, side) in [NotchBandStrip.Side.left, .right].enumerated() {
            var frame = CGRect(x: -40000 + CGFloat(i) * 1000, y: -40000, width: 790, height: 38)
            // Diagnostic only: on the main display's bottom-left corner, fully transparent and click-through.
            if env["NOTCHBAND_HARNESS_ONSCREEN_ALPHA0"] != nil, let main = NSScreen.screens.first {
                frame.origin = CGPoint(x: main.frame.minX + CGFloat(i) * 800, y: main.frame.minY)
            }
            let panel = NotchBandPanel(frame: frame)
            // Same hosting setup as NotchBandController.show(on:uuid:).
            if ProcessInfo.processInfo.environment["NOTCHBAND_HARNESS_CALAYER"] != nil {
                // Control: no SwiftUI — one layer whose opacity changes 15 times a second.
                let v = NSView(frame: CGRect(origin: .zero, size: frame.size)); v.wantsLayer = true
                let l = CALayer(); l.frame = CGRect(x: 10, y: 10, width: 9, height: 9); l.backgroundColor = NSColor.orange.cgColor
                v.layer!.addSublayer(l)
                Timer.scheduledTimer(withTimeInterval: 1.0 / 15, repeats: true) { _ in
                    MainActor.assumeIsolated {
                        NotchBandCalayerControlTicks += 1
                        CATransaction.begin(); CATransaction.setDisableActions(true)
                        l.opacity = Float(0.5 + 0.5 * sin(Date().timeIntervalSinceReferenceDate * 2 * .pi))
                        CATransaction.commit()
                    }
                }
                panel.contentView = v
                panel.setFrame(frame, display: false)
                panel.orderFrontRegardless()
                panels.append(panel)
                continue
            }
            let minimal = ProcessInfo.processInfo.environment["NOTCHBAND_HARNESS_MINIMAL"] != nil
            let host = NSHostingView(rootView: Group {
                if minimal {
                    // Control: one quiet cluster alone in the hosting view.
                    NotchBandSquares(project: projects.first { $0.state == .quiet }!).frame(width: 790, height: 38)
                } else {
                    NotchBandPanelView(store: store, side: side, width: 790, leftWidth: 790, height: 38)
                }
            })
            host.frame = CGRect(origin: .zero, size: frame.size)
            host.sizingOptions = []
            panel.contentView = host
            panel.setFrame(frame, display: false)
            if env["NOTCHBAND_HARNESS_ONSCREEN_ALPHA0"] != nil { panel.alphaValue = 0 }
            panel.orderFrontRegardless()
            panels.append(panel)
        }
        let onScreen = panels.filter { p in NSScreen.screens.contains { $0.frame.intersects(p.frame) } }.count
        print("HARNESS pid=\(ProcessInfo.processInfo.processIdentifier) panels=\(panels.count) on_any_screen=\(onScreen) seconds=\(seconds)")
        fflush(stdout)
        // No App Nap: measure the band at its full 15 fps (a napped harness halves the tick rate and the cost).
        let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "notchband CPU harness")
        let start = Date()
        // The real event loop (NSApplication.run), like the live app — not a bare RunLoop pump.
        Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in
            MainActor.assumeIsolated {
                NSApp.stop(nil)
                NSApp.postEvent(NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0,
                                                   windowNumber: 0, context: nil, subtype: 0, data1: 0, data2: 0)!, atStart: true)
            }
        }
        NSApplication.shared.run()
        ProcessInfo.processInfo.endActivity(activity)
        let elapsed = Date().timeIntervalSince(start)
        let frames = NotchBandClock.shared.ticks + NotchBandCalayerControlTicks
        print(String(format: "HARNESS clock_ticks=%d elapsed=%.1fs ticks_per_s=%.1f (each tick updates every live leaf) tick_wall_ms_avg=%.2f max=%.1f slow(>5ms)=%d",
                     frames, elapsed, Double(frames) / elapsed, NotchBandClock.shared.busySeconds * 1000 / Double(max(NotchBandClock.shared.ticks, 1)),
                     NotchBandClock.shared.maxTick * 1000, NotchBandClock.shared.slowTicks))
        panels.forEach { $0.close() }
    }
}

@MainActor private var NotchBandCalayerControlTicks = 0
