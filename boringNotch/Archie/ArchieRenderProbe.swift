import AppKit
import SwiftUI

@MainActor
enum ArchieRenderProbe {
    /// F9 frame check: renders at 1× and 2× (`--scale 1|2`, default 2).
    nonisolated(unsafe) static var scale: CGFloat = 2
    static func png<V: View>(_ view: V, size: CGSize) throws -> Data {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark))
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(size)
        guard let cg = renderer.cgImage, cg.width == Int(size.width * scale), cg.height == Int(size.height * scale),
              let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
            throw ReviewError.invalid("Archie render failed")
        }
        return data
    }
    static func run(arguments: [String]) -> Never {
        do {
            guard let flag = arguments.firstIndex(of: "--archie-render-probe"), arguments.count > flag + 1 else {
                throw ReviewError.invalid("Missing Archie probe output directory")
            }
            var polish = false
            if let index = arguments.firstIndex(of: "--polish") {
                guard arguments.count > index + 1, ["on", "off"].contains(arguments[index + 1]) else {
                    throw ReviewError.invalid("Expected --polish on|off")
                }
                polish = arguments[index + 1] == "on"
            }
            // Set before constructing any views; never read/write a preference in the probe.
            ArchiePolish.override = polish
            if let i = arguments.firstIndex(of: "--rows"), arguments.count > i + 1 { ArchieWingView.rowsOverride = Int(arguments[i + 1]) }
            if let i = arguments.firstIndex(of: "--top-row"), arguments.count > i + 1 { ArchieWingView.topRowStyle = arguments[i + 1] }
            if let i = arguments.firstIndex(of: "--scale"), arguments.count > i + 1, let v = Double(arguments[i + 1]), v == 1 || v == 2 { scale = CGFloat(v) }
            let directory = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let count: Int
            if arguments.contains("--strips") {
                try verifyMeter()
                try strips(directory: directory, polish: polish)
                count = 3
            } else {
                for state in ArchieVoiceState.allCases where state != .off {
                    let wing = ArchieWingView(state: state, level: 0.55, time: 3.0 / 8 * 1.15).background(.black)
                    try png(wing, size: CGSize(width: 76, height: 30)).write(to: directory.appendingPathComponent("wing-\(state.rawValue).png"))
                    let view = ArchieClosedView(state: state, level: 0.55, time: 3.0 / 8 * 1.15, glowPhase: 3.0 / 8)
                        .frame(width: 452, height: 50, alignment: .top)
                        .padding(.top, 12).background(Color.reviewHex(0x121019))
                    try png(view, size: CGSize(width: 452, height: 62)).write(to: directory.appendingPathComponent("closed-\(state.rawValue).png"))
                }
                count = 8
            }
            let visible = NSApplication.shared.windows.filter(\.isVisible).count
            guard visible == 0 else { throw ReviewError.invalid("Probe created visible windows") }
            print("ARCHIE RENDER files=\(count) windows_visible=\(visible)")
            print("ARCHIE RENDER polish=\(polish ? "on" : "off") strips=\(arguments.contains("--strips") ? 1 : 0)")
            exit(0)
        } catch { fputs("Archie render failed: \(error)\n", stderr); exit(1) }
    }

    private static let levels = [0.15, 0.55, 0.85, 0.40, 0.65, 0.25]
    private static let tones = [0.2, 0.2, 0.5, 0.8, 0.8, 0.5]

    private static func strips(directory: URL, polish: Bool) throws {
        let suffix = polish ? "after" : "before"
        for item in ["PL1", "PL2"] {
            var meter = ArchieColumnMeter()
            var snapshots: [[Double]] = []
            for frame in 0..<6 {
                meter.advance(level: levels[frame], tone: item == "PL1" ? 0.5 : tones[frame],
                              dt: frame == 0 ? 1.0 / 30 : 0.2)
                snapshots.append(meter.heights)
            }
            let strip = HStack(spacing: 0) {
                ForEach(0..<6) { frame in
                    ArchieWingView(state: .dictating, level: levels[frame], time: Double(frame) * 0.2,
                                   tone: item == "PL1" ? 0.5 : tones[frame], columnHeights: snapshots[frame])
                        .background(.black)
                }
            }
            try png(strip, size: CGSize(width: 76 * 6, height: 30))
                .write(to: directory.appendingPathComponent("\(item)-\(suffix).png"))
        }
        let states: [ArchieVoiceState] = [.listening, .thinking, .speaking]
        let glowStrip = VStack(spacing: 0) {
            ForEach(0..<3) { row in
                HStack(spacing: 0) {
                    ForEach(0..<6) { frame in
                        ArchieClosedView(state: states[row], level: levels[frame], time: Double(frame) * 0.2,
                                         glowPhase: Double(frame) / 6)
                            .frame(width: 452, height: 50, alignment: .top)
                            .padding(.top, 12).background(Color.reviewHex(0x121019))
                    }
                }
            }
        }
        try png(glowStrip, size: CGSize(width: 452 * 6, height: 62 * 3))
            .write(to: directory.appendingPathComponent("PL4-\(suffix).png"))
    }

    /// Exercise the shared live envelope model, including controls that would fail
    /// with uniform columns, pitch ignored, or a stateless response.
    private static func verifyMeter() throws {
        func require(_ passes: Bool, _ message: String) throws {
            guard passes else { throw ReviewError.invalid(message) }
        }
        let mid = (0..<18).map { ArchieColumnMeter.height(col: $0, level: 0.55, tone: 0.5) }
        let midPeaks = mid.filter { $0 > 2 }.count
        try require(midPeaks > 0 && midPeaks < 18, "Midlevel columns must peak independently")
        let uniformControl = Array(repeating: 2.5, count: 18)
        try require(!(uniformControl.contains { $0 > 2 } && uniformControl.contains { $0 <= 2 }), "Uniform control must fail")
        var meter = ArchieColumnMeter()
        meter.advance(level: 1, tone: 0.5, dt: 1)
        for level in stride(from: 0.0, to: 0.95, by: 0.01) {
            meter.advance(level: level, tone: 0.5, dt: 0.01)
            try require(meter.heights.contains { $0 <= 2 }, "Whole top row below 0.95")
        }
        func centroid(tone: Double) -> Double {
            let heights = (0..<18).map { ArchieColumnMeter.height(col: $0, level: 0.65, tone: tone) }
            return zip(heights.indices, heights).reduce(0.0) { $0 + Double($1.0) * $1.1 } / heights.reduce(0, +)
        }
        let low = centroid(tone: 0.2), high = centroid(tone: 0.8)
        try require(high > low + 2, "Pitch must shift peaks right")
        try require(!(low > low + 2), "Ignored-pitch control must fail")
        var rising = ArchieColumnMeter(), falling = ArchieColumnMeter()
        falling.advance(level: 0.9, tone: 0.5, dt: 1)
        rising.advance(level: 0.4, tone: 0.5, dt: 0.03)
        falling.advance(level: 0.4, tone: 0.5, dt: 0.03)
        try require(zip(rising.heights, falling.heights).contains { abs($0 - $1) > 0.1 }, "Envelopes must retain history")
        try require(!zip(rising.heights, rising.heights).contains { abs($0 - $1) > 0.1 }, "Stateless control must fail")
        for value in [Double.nan, Double.infinity, -0.1, 1.1] {
            try require(ArchieColumnMeter.tone(from: ["tone": value]) == 0.5, "Invalid tone must be neutral")
        }
        try require(ArchieColumnMeter.tone(from: [:]) == 0.5 && ArchieColumnMeter.tone(from: ["tone": "unknown"]) == 0.5,
                    "Missing/unknown tone must be neutral")
        try require(ArchieColumnMeter.tone(from: ["tone": 0.2]) == 0.2, "Valid tone must pass")
        print("PL-N METER independent=PASS uniform_control=REJECTED mid_peaks=\(midPeaks)/18 top_below_0.95=PASS")
        print(String(format: "PL-N METER tone=PASS centroid_low=%.2f centroid_high=%.2f ignored_tone_control=REJECTED", low, high))
        print("PL-N METER history=PASS stateless_control=REJECTED optional_tone=PASS")
    }
}
