import Defaults
import Foundation

/// The only flag reader. The offscreen probe overrides this without touching preferences.
enum ArchiePolish {
    static var override: Bool?
    static var isOn: Bool { override ?? Defaults[.archiePolishV65] }
}

/// Feed-owned envelopes: drawing never mutates state or invents per-frame randomness.
struct ArchieColumnMeter {
    // Port of Archie's SwarmMath.levelBarsCurves (seed 46, gain/onset/shape).
    static let curves: [(gain: Double, onset: Double, shape: Double)] = {
        var seed: UInt64 = 46
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 11) / Double(1 << 53)
        }
        return (0..<18).map { _ in
            (0.65 + 0.70 * next(), 0.15 * next(), 0.7 + 0.7 * next())
        }
    }()
    private static let quietColumn = curves.indices.min { curves[$0].gain < curves[$1].gain }!
    private(set) var heights = Array(repeating: 0.0, count: 18)

    /// Meter-1111 option 1 (the user 11-17): Listening and Speaking use the approved
    /// dictation columns too, so dots move only with sound and go dark in silence.
    static func drives(_ state: ArchieVoiceState) -> Bool {
        ArchiePolish.isOn && [.listening, .speaking, .dictating].contains(state)
    }

    /// Optional protocol field; unknown, nonfinite or out-of-range values use neutral pitch.
    static func tone(from info: [AnyHashable: Any]) -> Double {
        guard let tone = info["tone"] as? Double, tone.isFinite, (0...1).contains(tone) else { return 0.5 }
        return tone
    }

    static func height(col: Int, level: Double, tone: Double) -> Double {
        let curve = curves[col]
        let x = max(0, (min(1, max(0, level)) - curve.onset) / (1 - curve.onset))
        let position = Double(col) / 17
        let distance = (position - tone) / 0.32
        let pitchResponse = 0.55 + 0.95 * exp(-0.5 * distance * distance)
        let height = min(3, 2.4 * curve.gain * pow(x, curve.shape) * pitchResponse)
        return limited(height, col: col, level: level)
    }

    /// Retain a dark top cell below 0.95, including release from a full-scale peak.
    static func limited(_ height: Double, col: Int, level: Double) -> Double {
        level < 0.95 && col == quietColumn ? min(1.95, height) : height
    }

    mutating func advance(level: Double, tone: Double, dt: Double) {
        for col in heights.indices {
            let target = Self.height(col: col, level: level, tone: tone)
            let curve = Self.curves[col]
            // 62.8.2: 0.3x / 0.2x the 11-06 envelopes, so each syllable rises and falls on its own at 40 Hz.
            let attack = 0.3 * (0.018 + 0.065 * (curve.shape - 0.7) / 0.7)
            let decay = 0.2 * (0.075 + 0.170 * (curve.gain - 0.65) / 0.70)
            let tau = target > heights[col] ? attack : decay
            heights[col] = Self.limited(target + (heights[col] - target) * exp(-max(0, dt) / tau),
                                       col: col, level: level)
        }
    }
}
