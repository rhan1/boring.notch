// NotchBandController.swift — shows the band beside the notch while a notched display's current Space is full screen.
// Two click-through panels per display, sized to `auxiliaryTopLeftArea` / `auxiliaryTopRightArea`; never over the
// notch, never key, never main. Data: the Archie snapshot every 2 s and IndicesManager's quotes, only while visible.
import AppKit
import Combine
import Defaults
import SwiftUI

/// Everything the band draws; one store shared by every panel.
@MainActor
final class NotchBandStore: ObservableObject {
    @Published var projects: [NotchBandProject] = []
    @Published var focusSlug: String?
    @Published var markets: [NotchBandMarket] = []
    /// Animations run only while true.
    @Published var visible = false
    /// Hidden while the pointer is in the top band (the full-screen menu bar slides down there).
    @Published var menuBarRevealed = false
    private(set) var unknownStatuses: [String] = []

    private let snapshotURL: URL
    private let tracker: NotchBandFocusTracker

    init(snapshotURL: URL, transcriptRoot: URL) {
        self.snapshotURL = snapshotURL
        tracker = NotchBandFocusTracker(transcriptDate: NotchBandFocusTracker.transcriptLookup(root: transcriptRoot))
    }

    func reload(now: Date = Date()) {
        let fm = FileManager.default
        guard let data = fm.contents(atPath: snapshotURL.path),
              let snapshot = try? JSONDecoder().decode(NotchBandSnapshot.self, from: data) else {
            if !projects.isEmpty { projects = [] }
            return
        }
        let mtime = (try? fm.attributesOfItem(atPath: snapshotURL.path))?[.modificationDate] as? Date
        let result = NotchBandMapping.projects(from: snapshot, fileDate: mtime, now: now)
        let focus = tracker.focus(snapshot: snapshot, projects: result.projects, now: now)
        if result.unknownStatuses != unknownStatuses {
            unknownStatuses = result.unknownStatuses
            if !unknownStatuses.isEmpty { NSLog("NotchBand: unmapped Archie statuses shown as quiet: %@", unknownStatuses.joined(separator: ",")) }
        }
        if result.projects != projects { projects = result.projects }
        if focus != focusSlug { focusSlug = focus }
    }
}

/// A borderless, click-through, non-activating panel.
final class NotchBandPanel: NSPanel {
    init(frame: NSRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        // Below the menu bar (mainMenu = 24): if the full-screen menu bar slides down it draws over the band.
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue - 1)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The SwiftUI root of one panel. TimelineView ticks at ≤ 15 fps and pauses when the band is hidden.
struct NotchBandPanelView: View {
    @ObservedObject var store: NotchBandStore
    var side: NotchBandStrip.Side
    var width: CGFloat
    var leftWidth: CGFloat
    var height: CGFloat

    var body: some View {
        let layout = NotchBandLayout.measured(projects: store.projects, focusSlug: store.focusSlug, stripWidth: leftWidth)
        TimelineView(.animation(minimumInterval: NotchBandTokens.frameInterval, paused: !store.visible || store.menuBarRevealed)) { context in
            let t = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)
            NotchBandStrip(side: side, layout: layout, markets: store.markets, t: t, width: width)
                .frame(width: width, height: height)
        }
        .opacity(store.menuBarRevealed ? 0 : 1)
        .animation(.easeOut(duration: 0.15), value: store.menuBarRevealed)
        .environment(\.colorScheme, .dark)
    }
}

@MainActor
final class NotchBandController {
    static let shared = NotchBandController()

    let store: NotchBandStore
    private var panels: [String: (left: NotchBandPanel, right: NotchBandPanel, frame: CGRect)] = [:]
    private var cancellables: Set<AnyCancellable> = []
    private var snapshotTimer: Timer?
    private var pointerTimer: Timer?
    private var started = false

    private init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        store = NotchBandStore(
            snapshotURL: home.appendingPathComponent(".claude/run-status/archie-snapshot.json"),
            transcriptRoot: home.appendingPathComponent(".claude/projects", isDirectory: true))
    }

    func start() {
        guard !started, !ReviewRuntime.active else { return }
        started = true
        FullscreenMediaDetector.shared.$fullscreenScreens
            .removeDuplicates()
            .sink { [weak self] _ in Task { @MainActor in self?.evaluate() } }
            .store(in: &cancellables)
        Defaults.publisher(.notchBandEnabled)
            .sink { [weak self] _ in Task { @MainActor in self?.evaluate() } }
            .store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in Task { @MainActor in self?.evaluate() } }
            .store(in: &cancellables)
        IndicesManager.shared.$quotes
            .map { $0.map(NotchBandMarket.from) }
            .sink { [weak self] in self?.store.markets = $0 }
            .store(in: &cancellables)
        evaluate()
    }

    /// Screens that get the band: a notch, both auxiliary areas, full screen right now, setting on.
    private func eligibleScreens() -> [(String, NSScreen)] {
        guard Defaults[.notchBandEnabled] else { return [] }
        let full = FullscreenMediaDetector.shared.fullscreenScreens
        return NSScreen.screens.compactMap { screen in
            guard let uuid = screen.displayUUID, full.contains(uuid), screen.safeAreaInsets.top > 0,
                  screen.auxiliaryTopLeftArea != nil, screen.auxiliaryTopRightArea != nil else { return nil }
            return (uuid, screen)
        }
    }

    func evaluate() {
        let eligible = eligibleScreens()
        let keep = Set(eligible.map(\.0))
        for (uuid, entry) in panels where !keep.contains(uuid) {
            entry.left.orderOut(nil); entry.right.orderOut(nil)
            entry.left.close(); entry.right.close()
            panels.removeValue(forKey: uuid)
        }
        for (uuid, screen) in eligible { show(on: screen, uuid: uuid) }
        setActive(!panels.isEmpty)
    }

    private func show(on screen: NSScreen, uuid: String) {
        let f = screen.frame
        let height = screen.safeAreaInsets.top
        let lw = screen.auxiliaryTopLeftArea?.width ?? 0
        let rw = screen.auxiliaryTopRightArea?.width ?? 0
        let leftFrame = CGRect(x: f.minX, y: f.maxY - height, width: lw, height: height)
        let rightFrame = CGRect(x: f.maxX - rw, y: f.maxY - height, width: rw, height: height)
        if let existing = panels[uuid], existing.frame == f {
            existing.left.orderFrontRegardless(); existing.right.orderFrontRegardless()
            return
        }
        if let old = panels[uuid] { old.left.close(); old.right.close() }
        func make(_ frame: CGRect, _ side: NotchBandStrip.Side) -> NotchBandPanel {
            let panel = NotchBandPanel(frame: frame)
            let host = NSHostingView(rootView: NotchBandPanelView(store: store, side: side, width: frame.width, leftWidth: lw, height: height))
            host.frame = CGRect(origin: .zero, size: frame.size)
            panel.contentView = host
            panel.setFrame(frame, display: false)
            panel.orderFrontRegardless()
            return panel
        }
        panels[uuid] = (make(leftFrame, .left), make(rightFrame, .right), f)
    }

    private func setActive(_ active: Bool) {
        guard active != store.visible else { return }
        store.visible = active
        if active {
            store.reload()
            IndicesManager.shared.acquire("band")
            snapshotTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.store.reload() }
            }
            pointerTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.checkPointer() }
            }
        } else {
            snapshotTimer?.invalidate(); snapshotTimer = nil
            pointerTimer?.invalidate(); pointerTimer = nil
            IndicesManager.shared.release("band")
            store.menuBarRevealed = false
        }
    }

    /// In a full-screen Space the menu bar slides down when the pointer reaches the top edge; get out of its way.
    private func checkPointer() {
        let p = NSEvent.mouseLocation
        let revealed = panels.values.contains { entry in
            let f = entry.frame
            return p.x >= f.minX && p.x <= f.maxX && p.y >= f.maxY - 40 && p.y <= f.maxY + 1
        }
        if revealed != store.menuBarRevealed { store.menuBarRevealed = revealed }
    }
}
