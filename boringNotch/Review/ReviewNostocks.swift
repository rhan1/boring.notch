import AppKit
import Defaults
import SwiftUI

/// notch-nostocks (12-11): `boringNotch --render-review <outdir> --nostocks [--camera] [--name <file>]`
/// renders the open notch's content offscreen at 2x exactly as ContentView lays it out (header row
/// left out like the built deck review, side insets and bottom padding included), with the review
/// music and calendar fixtures. `--camera` opens the mirror column (its placeholder: no capture
/// session ever starts in review mode). Prints `NOSTOCKS <file> <w>x<h>pt`.
@MainActor
enum ReviewNostocks {
    static func deckWidth(vm: BoringViewModel) -> CGFloat { vm.currentOpenSize.width }

    static func run(arguments: [String]) -> Never {
        do {
            guard let flag = arguments.firstIndex(of: "--render-review"), flag + 1 < arguments.count else {
                throw ReviewError.invalid("Usage: boringNotch --render-review <outdir> --nostocks")
            }
            let camera = arguments.contains("--camera")
            let name = arguments.firstIndex(of: "--name").flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil }
                ?? (camera ? "after-camera.png" : "after.png")
            let fixtures = try ReviewFixtures()
            try ReviewRuntime.configure()
            try ReviewNetwork.proveTrap()
            NSApplication.shared.setActivationPolicy(.prohibited)
            if camera {
                // Volatile argument domain only; the real preferences are never written.
                var volatile = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)
                volatile["showMirror"] = true
                UserDefaults.standard.setVolatileDomain(volatile, forName: UserDefaults.argumentDomain)
                WebcamManager.shared.cameraAvailable = true
            }
            MusicManager.reviewFixture(artwork: fixtures.album)
            let vm = BoringViewModel()
            vm.open()
            if camera { vm.isCameraExpanded = true }
            let inset = (Defaults[.cornerRadiusScaling] ? cornerRadiusInsets.opened.top : cornerRadiusInsets.opened.bottom) + 12
            let size = CGSize(width: deckWidth(vm: vm), height: openNotchSize.height)
            let hosting = NSHostingView(rootView: NostocksDeck(vm: vm, size: size, inset: inset)
                .environment(\.colorScheme, .dark)
                .transaction { $0.animation = nil; $0.disablesAnimations = true })
            let window = NSWindow(contentRect: CGRect(origin: .zero, size: size),
                                  styleMask: .borderless, backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            window.contentView = hosting
            hosting.frame = CGRect(origin: .zero, size: size)
            hosting.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.6))
            hosting.layoutSubtreeIfNeeded()
            guard !window.isVisible, let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil,
                pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else {
                throw ReviewError.invalid("Cannot allocate offscreen deck")
            }
            bitmap.size = size
            hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
            guard !window.isVisible, let data = bitmap.representation(using: .png, properties: [:]) else {
                throw ReviewError.invalid("Offscreen deck capture failed")
            }
            window.contentView = nil
            window.close()
            let out = URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)
            try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
            try data.write(to: out.appendingPathComponent(name), options: .atomic)
            let visible = NSApplication.shared.windows.filter { $0.isVisible }.count
            print("NOSTOCKS \(name) \(Int(size.width))x\(Int(size.height))pt inset=\(Int(inset)) camera=\(camera) windows_visible=\(visible) network=\(ReviewNetwork.requests)")
            exit(visible == 0 && ReviewNetwork.requests == 0 ? 0 : 1)
        } catch {
            fputs("nostocks render failed: \(error)\n", stderr)
            exit(1)
        }
    }
}

/// ContentView's open layout without the header row: 38 pt header + 8 pt gap on top, the corner
/// inset + 12 on each side, 12 at the bottom, black surface clipped to the open NotchShape.
private struct NostocksDeck: View {
    @ObservedObject var vm: BoringViewModel
    let size: CGSize
    let inset: CGFloat
    @Namespace private var albumArtNamespace
    var body: some View {
        NotchHomeView(albumArtNamespace: albumArtNamespace)
            .environmentObject(vm)
            .padding(.top, 46)
            .padding(.horizontal, inset)
            .padding(.bottom, 12)
            .frame(width: size.width, height: size.height, alignment: .top)
            .background(.black)
            .clipShape(NotchShape(topCornerRadius: cornerRadiusInsets.opened.top, bottomCornerRadius: cornerRadiusInsets.opened.bottom))
    }
}
