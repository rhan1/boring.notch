import AppKit
import SwiftUI

@MainActor
enum ArchieRenderProbe {
    static func png<V: View>(_ view: V, size: CGSize) throws -> Data {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark))
        renderer.scale = 2
        renderer.proposedSize = ProposedViewSize(size)
        guard let cg = renderer.cgImage, cg.width == Int(size.width * 2), cg.height == Int(size.height * 2),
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
            let directory = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            for state in ArchieVoiceState.allCases where state != .off {
                let wing = ArchieWingView(state: state, level: 0.55, time: 3.0 / 8 * 1.15).background(.black)
                try png(wing, size: CGSize(width: 76, height: 30)).write(to: directory.appendingPathComponent("wing-\(state.rawValue).png"))
                let view = ArchieClosedView(state: state, level: 0.55, time: 3.0 / 8 * 1.15, glowPhase: 3.0 / 8)
                    .frame(width: 452, height: 50, alignment: .top)
                    .padding(.top, 12).background(Color.reviewHex(0x121019))
                try png(view, size: CGSize(width: 452, height: 62)).write(to: directory.appendingPathComponent("closed-\(state.rawValue).png"))
            }
            print("ARCHIE RENDER files=8 windows_visible=0")
            exit(0)
        } catch { fputs("Archie render failed: \(error)\n", stderr); exit(1) }
    }
}
