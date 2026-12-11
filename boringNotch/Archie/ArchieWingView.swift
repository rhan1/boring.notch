import SwiftUI

extension ArchieVoiceState {
    // ported from archie DesignTokens.swift:250-253,286-290 (UI/).
    var glowHex: [UInt32] {
        switch self {
        case .listening: [0x14ffd6, 0x2b9dff, 0xff2d95]
        case .thinking: [0x12d7ff, 0x6366f1, 0xc0aeff]
        case .speaking: [0x6b5bff, 0xc0aeff, 0xff2d95]
        case .dictating: [0xff7a18, 0xff2d95, 0x14ffd6]
        case .off: [0, 0, 0]
        }
    }
    var glowColors: [Color] { glowHex.map { Color.archieP3($0) } }
    var polishGlowColors: [Color] {
        let hex: [UInt32]
        switch self {
        case .listening: hex = [0x14ffd6, 0x2b9dff]
        case .thinking: hex = [0x12d7ff, 0x6366f1]
        case .speaking: hex = [0x6b5bff, 0xc0aeff]
        // Retain today's voice-spectrum dictation family (DesignTokens:286–290).
        case .dictating: hex = glowHex
        case .off: hex = [0, 0]
        }
        return hex.map { Color.archieP3($0) }
    }
}

extension Color {
    static func archieP3(_ hex: UInt32) -> Color {
        Color(.displayP3, red: Double((hex >> 16) & 255) / 255,
              green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// A local PORT, never an imported Archie target. The selected v29 references
/// predate dialogueBars; these are the retained voiceSpectrum/violet formulas.
struct ArchieWingView: View {
    let state: ArchieVoiceState
    let level: Double
    let time: Double
    var tone: Double = 0.5
    var columnHeights: [Double] = []
    /// F9 render-only: 4 = one extra row ABOVE the three, frame and square size unchanged.
    nonisolated(unsafe) static var rowsOverride: Int? = nil
    /// F9 render-only palette for the new top row: "amber" (new colour) or "repeat" (same as row 1).
    nonisolated(unsafe) static var topRowStyle: String = "amber"
    /// F9 (the user 12-10, pick A) + notch-4rows (the user 12-11): EVERY state's meter has FOUR rows — the new row sits above
    /// the three, inside the existing black space; frame, square size, gaps and label unchanged. `--rows 3` renders
    /// the old 3-row meter for every state (probe / review renders only).
    private var rowCount: Int { Self.rowsOverride ?? 4 }

    // Top-row colours (low → high), one named pair per state; the user picks on a page, these are the defaults.
    /// Dictating top row (F9 pick A): amber.
    static let dictatingTopRowLow: UInt32 = 0xff7a18
    static let dictatingTopRowHigh: UInt32 = 0xffc21a
    /// Listening top row: the same amber as dictating.
    static let listeningTopRowLow: UInt32 = 0xff7a18
    static let listeningTopRowHigh: UInt32 = 0xffc21a
    /// Speaking top row: light violet, lighter than its violet rows.
    /// Speaking top row: amber like dictating (the user 12-11 kept the "yellowish tint").
    static let speakingTopRowHigh: UInt32 = 0xffc21a
    /// Thinking top row: the same cyan as its rows (the sweep, not a low/high pair, drives it).
    static let thinkingTopRow: UInt32 = 0x12d7ff
    /// Thinking stack pitch: 4.4 pt squares + 0.8 pt gaps; extra rows sit one pitch above each other, UPWARD only.
    private static let thinkingPitch = 4.4 + 0.8

    var body: some View {
        Group {
            if state == .thinking {
                // ported from archie Rendering.swift:889-916: the selected v29
                // thinking reference uses SwiftUI's two stacked colour shadows.
                // notch-4rows: the shipped 3-row stack keeps its exact layout (so SwiftUI's pixel rounding and the
                // bottom row stay put); each extra row is drawn BEHIND it, one pitch higher per row, the way a
                // taller VStack would stack it (earlier rows underneath). The sweep depends on the column only, so
                // every row sweeps with the same timing and per-column phase. `--rows 3` = the old stack.
                VStack(spacing: 0.8) {
                    ForEach(0..<3) { row in thinkingRow(row: rowCount - 3 + row, hex: 0x12d7ff) }
                }
                .background(alignment: .top) {
                    ZStack(alignment: .top) {
                        ForEach(0..<max(0, rowCount - 3), id: \.self) { row in
                            thinkingRow(row: row, hex: Self.thinkingTopRow)
                                .offset(y: -Double(rowCount - 3 - row) * Self.thinkingPitch)
                        }
                    }
                }
                .padding(12).scaleEffect(76 / 116.8)
            } else {
                Canvas { context, size in
                    context.withCGContext { cg in draw(in: cg, size: size) }
                }
            }
        }.frame(width: 76, height: 30)
    }

    private func thinkingRow(row: Int, hex: UInt32) -> some View {
        HStack(spacing: 0.8) {
            ForEach(0..<18) { col in
                let value = sample(row: row, col: col)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color.archieP3(hex))
                    .frame(width: 4.4, height: 4.4)
                    .scaleEffect(value.scale)
                    // v29 f03 has full-colour cyan cores. Keep
                    // the timed sweep in the scale and halo;
                    // dim cores dominated the smaller 76pt port.
                    .shadow(color: Color.archieP3(hex).opacity(value.opacity), radius: 3 * value.lit)
                    .shadow(color: Color.archieP3(hex).opacity(value.opacity), radius: 7 * value.lit)
            }
        }
    }

    private func draw(in context: CGContext, size: CGSize) {
        // ported from archie DesignTokens.swift:325-330,372-373.
        // v29 used 4.4pt dots (documented at :325); keep the reference geometry.
        let dot = 4.4, gap = 0.8, columns = 18, rows = rowCount
        // ported from archie SwarmLayerStrip.swift:220-256, DesignTokens.swift:405.
        let margin = 12.0, radii = [3.0, 7.0, 12.0], intensity = 0.45
        let width = Double(columns) * dot + Double(columns - 1) * gap + 2 * margin
        // Geometry of the shipped 3-row grid decides scale and placement; extra rows sit ABOVE it.
        let baseHeight = 3 * dot + 2 * gap + 2 * margin
        let factor = min(size.width / width, size.height / baseHeight)
        let extra = Double(rows - 3) * (dot + gap)
        context.translateBy(x: (size.width - width * factor) / 2, y: (size.height - baseHeight * factor) / 2 - extra * factor)
        context.scaleBy(x: factor, y: factor)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.displayP3) else { return }
        var cells: [(CGPath, CGColor, Double, Double)] = []
        for row in 0..<rows {
            for col in 0..<columns {
                let sample = sample(row: row, col: col)
                let cellSize = dot * sample.scale
                let rect = CGRect(x: margin + Double(col) * (dot + gap) + (dot - cellSize) / 2,
                                  y: margin + Double(row) * (dot + gap) + (dot - cellSize) / 2,
                                  width: cellSize, height: cellSize)
                // ported from archie SwarmLayerStrip.swift:1272-1275 (rounded square cores).
                let path = CGPath(roundedRect: rect, cornerWidth: 1, cornerHeight: 1, transform: nil)
                let color = CGColor(colorSpace: colorSpace, components: [sample.rgb.0, sample.rgb.1, sample.rgb.2, 1])!
                cells.append((path, color, sample.opacity, sample.lit))
            }
        }
        // ported from archie SwarmLayerStrip.swift:1245-1298: halos first, cores second.
        for (path, color, opacity, lit) in cells where lit > 0.01 {
            for (index, radius) in radii.enumerated().reversed() {
                context.saveGState()
                context.setAlpha(opacity * intensity / Double(index + 1))
                context.setShadow(offset: .zero, blur: radius * lit, color: color)
                context.addPath(path); context.setFillColor(color); context.fillPath()
                context.restoreGState()
            }
        }
        for (path, color, opacity, _) in cells {
            context.saveGState(); context.setAlpha(opacity)
            context.addPath(path); context.setFillColor(color); context.fillPath()
            context.restoreGState()
        }
    }

    private struct Sample {
        let scale: Double
        let opacity: Double
        let rgb: (Double, Double, Double)
        let lit: Double
    }
    private func rgb(_ hex: UInt32) -> (Double, Double, Double) {
        (Double((hex >> 16) & 255) / 255, Double((hex >> 8) & 255) / 255, Double(hex & 255) / 255)
    }
    private func sample(row: Int, col: Int) -> Sample {
        if state == .thinking {
            // ported from archie SwarmMath.swift:576-588: cyan sweep, 1.15s / 0.05 column delay.
            let period = 1.15
            let raw = (time - Double(17 - col) * 0.05).truncatingRemainder(dividingBy: period)
            let x = (raw >= 0 ? raw : raw + period) / period
            let value = 0.36 + 0.64 * max(0, cos((x - 0.28) * .pi * 2.6))
            return Sample(scale: 0.92 + 0.08 * ((value - 0.36) / 0.64), opacity: value, rgb: rgb(0x12d7ff), lit: value)
        }
        // ported from archie SwarmMath.swift:211-223,273-276,551-574,600-633.
        let band = [1.00,0.98,0.95,1.00,0.92,0.96,0.88,0.93,0.86,0.90,0.83,0.87,0.80,0.85,0.78,0.82,0.76,0.80]
        let thresholds = [0.58, 0.28, 0.0], spans = [0.36, 0.36, 0.30]
        let c = Double(col)
        let jitter = 0.72 + 0.28 * sin(time * (6.2 + c * 0.53) + c * 2.1) * (0.6 + 0.4 * sin(time * 2.3 + c))
        let speaking = state == .speaking
        let amplitude = speaking ? max(0.12, level * band[col] * (0.80 + 0.20 * jitter) * 1.22)
                                 : max(0.135, level * band[col] * jitter * 1.30)
        let lit: Double
        if ArchieColumnMeter.drives(state) {
            let height = columnHeights.count == 18 ? columnHeights[col]
                : ArchieColumnMeter.height(col: col, level: level, tone: tone)
            let scaled = ArchieColumnMeter.limited(height, col: col, level: level) * Double(rowCount) / 3
            lit = min(1, max(0, scaled - Double(rowCount - 1 - row)))
        } else {
            let r = row - (rowCount - 3)
            lit = r < 0 ? min(1, max(0, (amplitude - 0.80) / 0.20)) : min(1, max(0, (amplitude - thresholds[r]) / spans[r]))
        }
        // ported from archie DesignTokens.swift:286-290 / SwarmMath.swift:618-630.
        let low: [UInt32] = speaking ? [0xa396ff, 0x6b5bff, 0x201b4c] : [0xff2d95, 0x2b9dff, 0x0d2251]
        let high: [UInt32] = speaking ? [0xc0aeff, 0xa396ff, 0x6b5bff] : [0xff7a18, 0xff2d95, 0x14ffd6]
        let r3 = row - (rowCount - 3)
        let pair: (UInt32, UInt32) = switch state {
        case .speaking: (Self.speakingTopRowLow, Self.speakingTopRowHigh)
        case .listening: (Self.listeningTopRowLow, Self.listeningTopRowHigh)
        default: (Self.dictatingTopRowLow, Self.dictatingTopRowHigh)
        }
        let topLow: UInt32 = Self.topRowStyle == "amber" ? pair.0 : low[0]
        let topHigh: UInt32 = Self.topRowStyle == "amber" ? pair.1 : high[0]
        let a = rgb(r3 < 0 ? topLow : low[r3]), b = rgb(r3 < 0 ? topHigh : high[r3])
        return Sample(scale: 0.92 + 0.08 * lit, opacity: 0.10 + 0.90 * lit,
                      rgb: (a.0 + (b.0 - a.0) * lit, a.1 + (b.1 - a.1) * lit, a.2 + (b.2 - a.2) * lit), lit: lit)
    }
}
