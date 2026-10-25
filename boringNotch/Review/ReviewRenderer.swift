import AppKit
import CryptoKit
import SwiftUI
import ObjectiveC.runtime

/// This entry point never constructs the live App, delegate, managers, or services.
@MainActor
enum ReviewRenderer {
    private struct Entry: Encodable {
        let file: String
        let view: String
        let variant: String
        let frame: Int?
        let fixture: String
        let sha: String
        let widthPoints: Int
        let heightPoints: Int
        let scale: Int
        enum CodingKeys: String, CodingKey {
            case file, view, variant, frame, fixture, sha, widthPoints, heightPoints, scale
        }
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(file, forKey: .file)
            try c.encode(view, forKey: .view)
            try c.encode(variant, forKey: .variant)
            try c.encode(frame, forKey: .frame) // explicit null for static renders
            try c.encode(fixture, forKey: .fixture)
            try c.encode(sha, forKey: .sha)
            try c.encode(widthPoints, forKey: .widthPoints)
            try c.encode(heightPoints, forKey: .heightPoints)
            try c.encode(scale, forKey: .scale)
        }
    }

    static func run(arguments: [String]) -> Never {
        do {
            guard let flag = arguments.firstIndex(of: "--render-review"), flag + 1 < arguments.count else {
                throw ReviewError.invalid("Usage: boringNotch --render-review <outdir>")
            }
            // Audit every NSWindow initializer, including transient/closed windows.
            // The normal-launch path never installs this observer or replacement.
            ReviewWindowAudit.install()
            let fixtures = try ReviewFixtures()
            let out = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            // Keep the closed size fixture stable across cold builds and displays.
            let closed = CGSize(width: 224, height: 38)
            var rendered: [(Entry, Data)] = []
            func render<V: View>(_ view: V, file: String, name: String, variant: String, frame: Int? = nil,
                                 fixture: String, size: CGSize) throws {
                let renderer = ImageRenderer(content: view.id(file).environment(\.colorScheme, .dark))
                renderer.scale = 2
                renderer.proposedSize = ProposedViewSize(size)
                guard let cg = renderer.cgImage,
                      cg.width == Int(size.width * 2), cg.height == Int(size.height * 2),
                      let data = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else {
                    throw ReviewError.invalid("Failed 2x render: \(file)")
                }
                rendered.append((Entry(file: file, view: name, variant: variant, frame: frame, fixture: fixture,
                    sha: SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined(),
                    widthPoints: Int(size.width), heightPoints: Int(size.height), scale: 2), data))
            }
            for variant in [ReviewDeckView.Variant.deck, .indices, .glass] {
                let stem = variant == .deck ? "d1" : variant == .indices ? "d3" : "d4"
                try render(ReviewDeckView(variant: variant, fixtures: fixtures), file: "\(stem).png",
                    name: "ReviewDeckView", variant: variant.rawValue, fixture: "ReviewFixtures/v1",
                    size: CGSize(width: 900, height: 200))
            }
            for frame in 0..<8 {
                for variant in [ReviewDeckView.Variant.listening, .speaking] {
                    let stem = variant == .listening ? "d2" : "d2s"
                    try render(ReviewDeckView(variant: variant, fixtures: fixtures, frame: frame), file: "\(stem)-f\(frame).png",
                        name: "ReviewDeckView", variant: variant.rawValue, frame: frame,
                        fixture: String(format: "ReviewFixtures/%@/f%02d.png", variant.rawValue, frame),
                        size: CGSize(width: 900, height: 200))
                }
                try render(ReviewClosedView(frame: fixtures.listening[frame], closedSize: closed), file: "d5-f\(frame).png",
                    name: "ReviewClosedView", variant: "closed-listening", frame: frame,
                    fixture: String(format: "ReviewFixtures/listening/f%02d.png", frame),
                    size: CGSize(width: closed.width + 180, height: closed.height))
            }
            guard ReviewWindowAudit.created == 0 else { throw ReviewError.invalid("Render created an NSWindow") }
            // Validate/render the entire set in memory before writing; missing fixtures write nothing.
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            for (entry, data) in rendered { try data.write(to: out.appendingPathComponent(entry.file), options: .atomic) }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(rendered.map(\.0)).write(to: out.appendingPathComponent("MANIFEST.json"), options: .atomic)
            print("RENDER files=\(rendered.count) scale=2 windows_created=\(ReviewWindowAudit.created)")
            exit(0)
        } catch {
            fputs("Review render failed: \(error)\n", stderr)
            exit(1)
        }
    }
}

/// Counts windows even if closed before exit. The replacement delegates to the original initializer.
private enum ReviewWindowAudit {
    static var created = 0
    static func install() {
        let original = class_getInstanceMethod(NSWindow.self, #selector(NSWindow.init(contentRect:styleMask:backing:defer:)))!
        let replacement = class_getInstanceMethod(NSWindow.self, #selector(NSWindow.review_init(contentRect:styleMask:backing:defer:)))!
        method_exchangeImplementations(original, replacement)
    }
}

private extension NSWindow {
    @objc func review_init(contentRect: NSRect, styleMask: NSWindow.StyleMask,
                           backing: NSWindow.BackingStoreType, defer flag: Bool) -> NSWindow {
        ReviewWindowAudit.created += 1
        return review_init(contentRect: contentRect, styleMask: styleMask, backing: backing, defer: flag)
    }
}
