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
        if arguments.contains("--band-proposals"), let i = arguments.firstIndex(of: "--render-review"), i + 1 < arguments.count {
            NSApplication.shared.setActivationPolicy(.prohibited)
            let out = URL(fileURLWithPath: arguments[i + 1], isDirectory: true)
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try ReviewBandProposals.run(out: out); exit(0) } catch { fputs("proposal render failed: \(error)\n", stderr); exit(1) }
        }
        if arguments.contains("--band-round6"), let i = arguments.firstIndex(of: "--render-review"), i + 1 < arguments.count {
            NSApplication.shared.setActivationPolicy(.prohibited)
            let out = URL(fileURLWithPath: arguments[i + 1], isDirectory: true)
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try ReviewBandRound6.run(out: out); exit(0) } catch { fputs("round6 render failed: \(error)\n", stderr); exit(1) }
        }
        if arguments.contains("--band-round5"), let i = arguments.firstIndex(of: "--render-review"), i + 1 < arguments.count {
            NSApplication.shared.setActivationPolicy(.prohibited)
            let out = URL(fileURLWithPath: arguments[i + 1], isDirectory: true)
            try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            do { try ReviewBandRound5.run(out: out); exit(0) } catch { fputs("round5 render failed: \(error)\n", stderr); exit(1) }
        }
        if arguments.contains("--nostocks") { ReviewNostocks.run(arguments: arguments) }
        if arguments.contains("--band") || arguments.contains("--band-cpu") { ReviewBandRenderer.run(arguments: arguments) }
        if !arguments.contains("--legacy-review") { runBuilt(arguments: arguments) }
        runLegacy(arguments: arguments)
    }

    private static func runLegacy(arguments: [String]) -> Never {
        do {
            guard let flag = arguments.firstIndex(of: "--render-review"), flag + 1 < arguments.count else {
                throw ReviewError.invalid("Usage: boringNotch --render-review <outdir>")
            }
            // Audit every NSWindow initializer, including transient/closed windows.
            // The normal-launch path never installs this observer or replacement.
            ReviewWindowAudit.install()
            let fixtures = try ReviewFixtures()
            NSApplication.shared.setActivationPolicy(.prohibited)
            let out = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            // Keep the closed size fixture stable across cold builds and displays.
            var rendered: [(Entry, Data)] = []
            // AppKit List requires a hosting window. These event-only windows are
            // deferred, never ordered, and closed before any files are written.
            func captureEvents<V: View>(_ view: V, size: CGSize) throws -> CGImage {
                let hosting = NSHostingView(rootView: view.environment(\.colorScheme, .dark))
                let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                    styleMask: .borderless, backing: .buffered, defer: true)
                window.isReleasedWhenClosed = false
                defer { window.close() }
                window.contentView = hosting
                hosting.frame = CGRect(origin: .zero, size: size)
                hosting.layoutSubtreeIfNeeded()
                // Allow the actual List to populate and its normal scroll action to settle.
                RunLoop.main.run(until: Date().addingTimeInterval(0.2))
                hosting.layoutSubtreeIfNeeded()
                guard !window.isVisible, let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,
                    pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
                    throw ReviewError.invalid("Cannot allocate invisible events capture")
                }
                bitmap.size = size
                hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
                guard !window.isVisible, let cg = bitmap.cgImage else {
                    throw ReviewError.invalid("Invisible events capture failed")
                }
                return cg
            }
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
            let todaySize = CGSize(width: 320 * 2, height: 190)
            let today = NSImage(cgImage: try captureEvents(ReviewTodayEventsView(), size: todaySize), size: todaySize)
            try render(Image(nsImage: today).resizable().frame(width: 320 * 2, height: 190), file: "today-events.png", name: "EventListView", variant: "today-events",
                fixture: "ReviewFixtures/v3/events/today/3", size: CGSize(width: 320 * 2, height: 190))
            let tileSize = CGSize(width: 256, height: 78)
            let events = NSImage(cgImage: try captureEvents(ReviewEventsViewport(), size: tileSize), size: tileSize)
            try render(ReviewDeckView(fixtures: fixtures, eventsSnapshot: events), file: "e1.png", name: "ReviewDeckView", variant: "deck-v2",
                fixture: "ReviewFixtures/v3", size: CGSize(width: 924, height: 200))
            for (variant, stem) in [(ReviewIndicesView.Variant.rows, "e3a"), (.cards, "e3b")] {
                try render(ReviewIndicesView(variant: variant), file: "\(stem).png", name: "ReviewIndicesView", variant: stem,
                    fixture: "ReviewFixtures/v3/indices/40-points", size: CGSize(width: 280, height: 120))
            }
            var allOpacities: [Double] = []
            for state in ReviewVoiceState.allCases {
                let images = fixtures.frames(state)
                let luminances = try images.map { try ReviewFixtures.meanLuminance($0) }
                let low = luminances.min()!, high = luminances.max()!
                guard high > low else { throw ReviewError.invalid("Source energy has no motion: \(state)") }
                let opacities = luminances.map { 0.35 + ($0 - low) / (high - low) * 0.5 }
                allOpacities += opacities
                print("ENERGY state=\(state.rawValue) luminance=\(luminances) opacity=\(opacities)")
                let suffix = String(state.rawValue.prefix(1))
                for frame in 0..<8 {
                    let fixture = String(format: "ReviewFixtures/%@/f%02d.png", state.rawValue, frame)
                    try render(ReviewClosedView(frame: images[frame], state: state), file: "e2\(suffix)-f\(frame).png",
                        name: "ReviewClosedView", variant: "closed-\(state.rawValue)", frame: frame, fixture: fixture,
                        size: CGSize(width: 404, height: 38))
                    try render(ReviewGlowView(frame: images[frame], state: state, opacity: opacities[frame]),
                        file: "e4\(suffix)-f\(frame).png", name: "ReviewGlowView", variant: "glow-\(state.rawValue)",
                        frame: frame, fixture: fixture, size: CGSize(width: 248, height: 62))
                    if state == .listening {
                        try render(ReviewClosedView(frame: images[frame], state: state, tall: true), file: "e2b-f\(frame).png",
                            name: "ReviewClosedView", variant: "closed-tall", frame: frame, fixture: fixture,
                            size: CGSize(width: 404, height: 52))
                        try render(ReviewGlowView(frame: images[frame], state: state, opacity: opacities[frame], wings: true),
                            file: "e4w-f\(frame).png", name: "ReviewGlowView", variant: "closed-glow-wings", frame: frame,
                            fixture: fixture, size: CGSize(width: 428, height: 62))
                    }
                }
            }
            print("GLOW opacity_min=\(allOpacities.min()!) opacity_max=\(allOpacities.max()!) from_frame_luminance=1")
            let visibleWindows = NSApplication.shared.windows.filter { $0.isVisible }.count
            guard visibleWindows == 0 else { throw ReviewError.invalid("Render left a visible NSWindow") }
            guard ReviewWindowAudit.created == 2 else { throw ReviewError.invalid("Unexpected window outside event captures") }
            // Validate/render the entire set in memory before writing; missing fixtures write nothing.
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            for (entry, data) in rendered { try data.write(to: out.appendingPathComponent(entry.file), options: .atomic) }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(rendered.map(\.0)).write(to: out.appendingPathComponent("MANIFEST.json"), options: .atomic)
            print("RENDER files=\(rendered.count) scale=2 windows_visible=\(visibleWindows) windows_created=\(ReviewWindowAudit.created)")
            exit(0)
        } catch {
            fputs("Review render failed: \(error)\n", stderr)
            exit(1)
        }
    }

    /// Native production views, local fixtures, never-ordered hosting windows.
    private static func runBuilt(arguments: [String]) -> Never {
        do {
            guard let flag = arguments.firstIndex(of: "--render-review"), flag + 1 < arguments.count else {
                throw ReviewError.invalid("Usage: boringNotch --render-review <outdir>")
            }
            // notch-4rows render-only: `--rows 3` draws the old 3-row meter in every state (before/after from one
            // build); `--polish on|off` pins the meter mode instead of reading the preference.
            if let i = arguments.firstIndex(of: "--rows"), i + 1 < arguments.count { ArchieWingView.rowsOverride = Int(arguments[i + 1]) }
            if let i = arguments.firstIndex(of: "--polish"), i + 1 < arguments.count, ["on", "off"].contains(arguments[i + 1]) {
                ArchiePolish.override = arguments[i + 1] == "on"
            }
            let fixtures = try ReviewFixtures()
            try ReviewRuntime.configure()
            try ReviewNetwork.proveTrap()
            // Positive control calls the actual guarded access entry point; no
            // EKEventStore is instantiated and no permission request is made.
            var accessControlFinished = false
            Task { @MainActor in
                _ = try? await CalendarService().requestAccess(to: .event)
                accessControlFinished = true
            }
            let controlDeadline = Date().addingTimeInterval(2)
            while !accessControlFinished && Date() < controlDeadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            }
            guard accessControlFinished, ReviewRuntime.eventKitRequests == 1 else {
                throw ReviewError.invalid("EventKit counter positive control failed")
            }
            print("B4 EVENTKIT CONTROL blocked_access=counted requests=1")
            ReviewRuntime.eventKitRequests = 0
            ReviewWindowAudit.install()
            NSApplication.shared.setActivationPolicy(.prohibited)
            MusicManager.reviewFixture(artwork: fixtures.album)
            let vm = BoringViewModel()
            vm.open()
            var output: [(Entry, Data)] = []
            func append(_ data: Data, file: String, view: String, variant: String,
                        frame: Int? = nil, fixture: String, size: CGSize, scale: Int = 2) {
                output.append((Entry(file: file, view: view, variant: variant, frame: frame,
                    fixture: fixture, sha: SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined(),
                    widthPoints: Int(size.width), heightPoints: Int(size.height), scale: scale), data))
            }
            func captureDeck() throws -> Data {
                let size = openNotchSize
                let hosting = NSHostingView(rootView: BuiltReviewDeck(vm: vm)
                    .environment(\.colorScheme, .dark)
                    .transaction { $0.animation = nil; $0.disablesAnimations = true })
                let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                    styleMask: .borderless, backing: .buffered, defer: true)
                window.isReleasedWhenClosed = false
                defer { window.contentView = nil; window.close() }
                window.contentView = hosting
                hosting.frame = CGRect(origin: .zero, size: size)
                hosting.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.4))
                hosting.layoutSubtreeIfNeeded()
                guard !window.isVisible, let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,
                    pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
                    throw ReviewError.invalid("Cannot allocate invisible native deck")
                }
                bitmap.size = size
                hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
                guard !window.isVisible, let data = bitmap.representation(using: .png, properties: [:]) else {
                    throw ReviewError.invalid("Invisible native deck capture failed")
                }
                return data
            }
            append(try captureDeck(), file: "deck.png", view: "NotchHomeView", variant: "events",
                   fixture: "MusicManager.reviewFixture/CalendarManager.reviewEvents/IndicesManager.reviewFixture",
                   size: openNotchSize)
            CalendarManager.reviewEvents = []
            CalendarManager.shared.events = []
            append(try captureDeck(), file: "deck-empty.png", view: "NotchHomeView", variant: "empty",
                   fixture: "CalendarManager.reviewEvents/empty", size: openNotchSize)
            let levels = [0.10, 0.25, 0.40, 0.55, 0.70, 0.85, 0.70, 0.40]
            for state in ArchieVoiceState.allCases where state != .off {
                for frame in 0..<8 {
                    let view = ArchieClosedView(state: state, level: levels[frame],
                        time: Double(frame) / 8 * 1.15, glowPhase: Double(frame) / 8)
                        .frame(width: 452, height: 50, alignment: .top)
                        .background(Color.reviewHex(0x121019))
                    append(try ArchieRenderProbe.png(view, size: CGSize(width: 452, height: 50)),
                        file: "closed-\(state.rawValue)-f\(frame).png", view: "ArchieClosedView",
                        variant: state.rawValue, frame: frame, fixture: "level-ladder/phase-i-over-8",
                        size: CGSize(width: 452, height: 50))
                }
            }
            let references = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent(".claude/plans/archie-v29-voice-visuals")
            for state in ["listening", "speaking", "thinking"] {
                for frame in 0..<8 {
                    let source = references.appendingPathComponent(String(format: "%@/f%02d.png", state, frame))
                    let data = try Data(contentsOf: source)
                    guard let bitmap = NSBitmapImageRep(data: data) else {
                        throw ReviewError.invalid("Missing real Archie reference \(source.path)")
                    }
                    append(data, file: "archie-\(state)-f\(frame).png", view: "copied", variant: state,
                           frame: frame, fixture: source.path,
                           size: CGSize(width: bitmap.pixelsWide, height: bitmap.pixelsHigh), scale: 1)
                }
            }
            let visible = NSApplication.shared.windows.filter { $0.isVisible }.count
            guard visible == 0, ReviewWindowAudit.created == 2,
                  ReviewRuntime.eventKitRequests == 0, ReviewNetwork.requests == 0 else {
                throw ReviewError.invalid("Native review isolation failed windows=\(visible) created=\(ReviewWindowAudit.created) eventkit=\(ReviewRuntime.eventKitRequests) network=\(ReviewNetwork.requests)")
            }
            guard output.filter({ $0.0.view != "copied" }).count == 34, output.count == 58 else {
                throw ReviewError.invalid("Native review asset count failed")
            }
            let out = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            for (entry, data) in output {
                try data.write(to: out.appendingPathComponent(entry.file), options: .atomic)
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(output.map(\.0)).write(to: out.appendingPathComponent("MANIFEST.json"), options: .atomic)
            print("B4 EVENTKIT requests=0")
            print("B4 NETWORK requests=0")
            print("RENDER files=34 copied=24 scale=2 windows_visible=0 windows_created=2")
            exit(0)
        } catch {
            fputs("Native review render failed: \(error)\n", stderr)
            exit(1)
        }
    }
}

/// Content preview intentionally omits the unchanged header. Constructing its
/// Face ID control would initialize authentication/keychain services in review.
private struct BuiltReviewDeck: View {
    @ObservedObject var vm: BoringViewModel
    @Namespace private var albumArtNamespace
    var body: some View {
        NotchHomeView(albumArtNamespace: albumArtNamespace)
            .environmentObject(vm)
            .padding(.top, 46) // Existing 38pt header and 8pt VStack gap.
            .frame(width: openNotchSize.width, height: openNotchSize.height, alignment: .top)
            .background(.black)
            .clipShape(NotchShape(topCornerRadius: 19, bottomCornerRadius: 24))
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
