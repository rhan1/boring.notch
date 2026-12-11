// NotchBandController.swift — shows the band beside the notch while a notched display's current Space is full screen.
// Two click-through panels per display, sized to `auxiliaryTopLeftArea` / `auxiliaryTopRightArea`; never over the
// notch, never key, never main. Data: the Archie snapshot every 2 s and IndicesManager's quotes, only while visible.
import AppKit
import Combine
import EventKit
import Defaults
import SwiftUI

/// Everything the band draws; one store shared by every panel.
@MainActor
final class NotchBandStore: ObservableObject {
    @Published var projects: [NotchBandProject] = []
    @Published var focusSlug: String?
    @Published var markets: [NotchBandMarket] = []
    /// Archie is not writing its snapshot (missing, unreadable or older than 2 min): no project data at all.
    @Published var archieOff = false
    @Published var alerts: [NotchBandAlert] = []
    /// Bumped once per NEWLY finished job: the panels run one green sweep across the bar (ideas page, item 2).
    @Published var sweepToken = 0
    @Published var call: NotchBandCall?
    @Published var load: NotchBandLoad?
    private let loadSampler = NotchBandLoadSampler()
    private var seenDone: Set<String>?
    private static let events = EKEventStore()
    /// Animations run only while true.
    @Published var visible = false
    /// Hidden while the pointer is in the top band (the full-screen menu bar slides down there).
    @Published var menuBarRevealed = false
    private(set) var unknownStatuses: [String] = []

    private let snapshotURL: URL
    private let tracker: NotchBandFocusTracker
    private let claudeDir: URL
    private let transcriptDate: (String) -> Date?

    init(snapshotURL: URL, transcriptRoot: URL) {
        self.snapshotURL = snapshotURL
        claudeDir = transcriptRoot.deletingLastPathComponent()
        transcriptDate = NotchBandFocusTracker.transcriptLookup(root: transcriptRoot)
        tracker = NotchBandFocusTracker(transcriptDate: transcriptDate)
    }

    func reload(now: Date = Date()) {
        let fm = FileManager.default
        if let l = loadSampler.sample(), l != load { load = l }
        let newAlerts = NotchBandAlerts.load(chainsDir: claudeDir.appendingPathComponent("chains"), now: now)
        if newAlerts != alerts { alerts = newAlerts }
        let doneNames = Set(newAlerts.filter { $0.kind == .done }.map(\.name))
        if let seen = seenDone, !doneNames.subtracting(seen).isEmpty { sweepToken += 1 }   // never on the first read
        seenDone = (seenDone ?? []).union(doneNames)
        let nextCall = Self.nextCall(now: now)
        if nextCall != call { call = nextCall }
        guard let data = fm.contents(atPath: snapshotURL.path),
              let snapshot = try? JSONDecoder().decode(NotchBandSnapshot.self, from: data) else {
            if !projects.isEmpty { projects = [] }
            if !archieOff { archieOff = true }
            return
        }
        let mtime = (try? fm.attributesOfItem(atPath: snapshotURL.path))?[.modificationDate] as? Date
        let stamp = NotchBandMapping.parseDate(snapshot.generatedAt) ?? mtime ?? .distantPast
        let off = now.timeIntervalSince(stamp) > NotchBandMapping.staleSnapshotAge
        if off != archieOff { archieOff = off }
        var result = NotchBandMapping.projects(from: snapshot, fileDate: mtime, now: now)
        // Focus = the project of the session that got the last prompt; the older inference is only the fallback.
        var focus: String?
        let sup = NotchBandPromptFocus.supplement(snapshot: snapshot, projects: result.projects, claudeDir: claudeDir, now: now,
                                                  transcriptDate: transcriptDate)
        // Just finished → green "done" for 20 min, then idle (the user 12-04); applied after the status mapping.
        for i in result.projects.indices {
            result.projects[i].state = NotchBandMapping.settled(result.projects[i].state, finishedAt: result.projects[i].lastActive, now: now)
        }
        result.projects.append(contentsOf: sup.extras)
        // Every project Archie knows (idle ones too) can own an open page; a page brings its project back onto the band.
        let known = Array(Set(result.projects.map(\.slug) + snapshot.agents.compactMap(\.project).filter { !$0.isEmpty }))
        let alive: (Int32) -> Bool = { kill($0, 0) == 0 || errno == EPERM }
        let dir = claudeDir
        let projectOf: (String) -> String? = { sid in
            snapshot.agents.first { $0.name == sid }?.project.flatMap { $0.isEmpty ? nil : $0 }
                ?? NotchBandPromptFocus.declaredProject(session: sid, claudeDir: dir)
        }
        let docked = NotchBandOpenPages.waitingFromDocks(claudeDir: claudeDir, slugs: known, isAlive: alive, projectOf: projectOf)
        var pages: [String: Date?] = docked.mapValues { Optional($0) }
        for slug in NotchBandOpenPages.waitingSlugs(stackURL: claudeDir.appendingPathComponent(".review-pane-stack"), slugs: known,
                                                    isAlive: alive) where pages[slug] == nil {
            pages[slug] = .some(nil)
        }
        for i in result.projects.indices {
            guard let since = pages[result.projects[i].slug] else { continue }
            result.projects[i].state = .needsYou
            result.projects[i].waitingFor = "review page"
            result.projects[i].waitingSince = since
        }
        for (slug, since) in pages where !result.projects.contains(where: { $0.slug == slug }) {
            result.projects.append(NotchBandProject(slug: slug, name: NotchBandMapping.displayName(slug), state: .needsYou,
                                                    task: nil, done: nil, total: nil, lastActive: now, sessions: [],
                                                    waitingSince: since, waitingFor: "review page"))
        }
        if let f = sup.focus {
            focus = f
        } else {
            focus = tracker.focus(snapshot: snapshot, projects: result.projects, now: now)
        }
        if result.unknownStatuses != unknownStatuses {
            unknownStatuses = result.unknownStatuses
            if !unknownStatuses.isEmpty { NSLog("NotchBand: unmapped Archie statuses shown as quiet: %@", unknownStatuses.joined(separator: ",")) }
        }
        if result.projects != projects { projects = result.projects }
        if focus != focusSlug { focusSlug = focus }
    }
}

extension NotchBandStore {
    /// The soonest event with a video link inside the countdown window. Uses the calendar access Boring Notch already
    /// has for its own calendar view; never asks for it (no prompt from the band).
    static func nextCall(now: Date) -> NotchBandCall? {
        let status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess || status == .authorized else {
            logCalendar("status=\(status.rawValue) (no read access)")
            // 12-04: the app had never been asked (status 0), so the pill could never show. Ask once; macOS shows its
            // own prompt. After a yes, the store is reset so it sees the calendars.
            if status == .notDetermined, !askedCalendar {
                askedCalendar = true
                events.requestFullAccessToEvents { granted, _ in if granted { events.reset() } }
            }
            return nil
        }
        let pred = events.predicateForEvents(withStart: now.addingTimeInterval(-NotchBandCall.tail),
                                             end: Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now)) ?? now,
                                             calendars: nil)
        // every timed event, except cancelled ones and ones the user declined
        let calls = events.events(matching: pred)
            .filter { e in
                !e.isAllDay && e.status != .canceled
                    && !(e.attendees ?? []).contains { $0.isCurrentUser && $0.participantStatus == .declined }
            }
            .map { NotchBandCall(title: ($0.title ?? "").isEmpty ? "Event" : $0.title!, start: $0.startDate) }
        let picked = NotchBandCall.pick(calls, now: now)
        logCalendar("status=\(status.rawValue) calendars=\(events.calendars(for: .event).count) timed=\(calls.count) picked=\(picked.map { "\($0.start)" } ?? "none")")
        return picked
    }
    /// One log line whenever the calendar answer changes (to diagnose a pill that does not appear).
    private static var lastCalendarLog = ""
    private static var askedCalendar = false
    private static func logCalendar(_ s: String) {
        guard s != lastCalendarLog else { return }
        lastCalendarLog = s
        let line = "\(Date()) \(s)\n"
        let url = URL(fileURLWithPath: "/tmp/notchband-calendar.log")
        if let h = try? FileHandle(forWritingTo: url) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }
        else { try? line.write(to: url, atomically: true, encoding: .utf8) }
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
        // 2026-12-03 live: at mainMenu − 1 (23) the band sat UNDER the black bar itself — the Window Server paints that
        // bar as a layer-24 window in full-screen Spaces — so nothing showed. statusBar (25) is above the black bar and
        // below an app's revealed title bar (26); when the menu bar slides down the pointer rule already fades the band.
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// How far the notch surface (Boring Notch's own window, drawn above the band) reaches past the bare notch on each
/// side, per display. ContentView publishes it on every width change; the idle colour strip, which now runs nearly to
/// the notch (the user 12-12), hides the squares under it. Changes only when the notch changes shape, never per frame.
final class NotchBandNotchReach: ObservableObject {
    static let shared = NotchBandNotchReach()
    @Published private(set) var byScreen: [String: CGFloat] = [:]
    func set(_ reach: CGFloat, screen: String?) {
        let key = screen ?? "", v = (max(0, reach) * 2).rounded() / 2
        if byScreen[key] != v { byScreen[key] = v }
    }
    func reach(screen: String) -> CGFloat { byScreen[screen] ?? byScreen[""] ?? 0 }
}

/// The SwiftUI root of one panel. Only the animated leaves tick (≤ 15 fps); they pause when the band is hidden.
struct NotchBandPanelView: View {
    @ObservedObject var store: NotchBandStore
    @ObservedObject private var notchReach = NotchBandNotchReach.shared
    var screenUUID: String = ""
    var side: NotchBandStrip.Side
    var width: CGFloat
    var leftWidth: CGFloat
    var notchWidth: CGFloat = 220
    var height: CGFloat

    var body: some View {
        let alerts = NotchBandAlert.shortened(store.alerts, knownSlugs: store.projects.map(\.slug))
        let layout = NotchBandLayout.measured(projects: store.projects, focusSlug: store.focusSlug, stripWidth: leftWidth, alerts: alerts)
        ZStack {
            NotchBandStrip(side: side, layout: layout, markets: store.markets, width: width, archieOff: store.archieOff,
                           alerts: alerts, call: store.call, load: store.load,
                           notchReach: side == .left ? notchReach.reach(screen: screenUUID) : 0)
            NotchBandSweepOverlay(token: store.sweepToken, panelX: side == .left ? 0 : leftWidth + notchWidth, width: width, height: height)
        }
            .frame(width: width, height: height)
            .environment(\.notchBandPaused, !store.visible || store.menuBarRevealed)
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
    /// Pink notch glow windows (one per band display), shown only while something needs you.
    private var glows: [String: (panel: NotchBandPanel, view: NotchBandGlowView)] = [:]
    private var layoutTimer: Timer?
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
        // A full-screen app can switch, or resize, without a Space change: re-check which app owns the top strip.
        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)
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
                  screen.auxiliaryTopLeftArea != nil, screen.auxiliaryTopRightArea != nil,
                  Self.topStripIsEmpty(on: screen) else { return nil }
            return (uuid, screen)
        }
    }

    /// 2026-12-03 (the user, first live check: "it went over the app itself"): some full-screen apps (Warp) draw into the
    /// strips beside the notch instead of leaving them black. The band only belongs where macOS left the strip empty:
    /// the front-most normal window on this screen must start at or below the notch's bottom edge. Window owner and
    /// bounds need no Screen Recording permission.
    static func topStripIsEmpty(on screen: NSScreen) -> Bool {
        guard let primary = NSScreen.screens.first else { return false }
        let f = screen.frame
        let topCG = primary.frame.maxY - f.maxY                     // this screen's top edge in CG (top-left) coords
        let stripBottomCG = topCG + screen.safeAreaInsets.top
        let screenCG = CGRect(x: f.minX, y: topCG, width: f.width, height: f.height)
        let me = Int(ProcessInfo.processInfo.processIdentifier)
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return false }
        // 1. An app window drawn IN the strip — e.g. Warp's full-screen title bar (layer 26, 1800 x 39 at the top,
        //    seen live 12-03) — means the app uses that space: no band. System chrome (the menu bar's own backing,
        //    the Dock, status items) does not count, nor do narrow windows (menu extras).
        let strip = CGRect(x: f.minX, y: topCG, width: f.width, height: screen.safeAreaInsets.top)
        let system: Set<String> = ["Window Server", "Dock", "Control Center", "SystemUIServer", "Notification Center", "Spotlight",
                                   "Screenshot", "screencaptureui",
                                   // macOS 27 draws the menu bar from its own process: a full-width 39 pt window at layer 25,
                                   // alpha 1, in the strip (seen 12-08 after the 27.2.1 update) — system chrome, not an app.
                                   "MenuBarAgent"]
        for w in list {
            // Full-screen apps keep their title bar as an INVISIBLE window in the strip (Warp: layer 26, alpha 0) and
            // only fade it in when you reveal it; only a visible one occupies the strip.
            guard (w[kCGWindowOwnerPID as String] as? Int) != me, !system.contains(w[kCGWindowOwnerName as String] as? String ?? ""),
                  ((w[kCGWindowAlpha as String] as? Double) ?? 1) > 0.05,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = b["X"], let y = b["Y"], let wd = b["Width"], let ht = b["Height"] else { continue }
            // Only a bar-shaped window counts (an app's title bar sits IN the strip, ~39 pt tall). A full-screen overlay —
            // e.g. the macOS Screenshot tool's leftover window (layer 24, 1800 × 1169, seen live 12-03) — is not an app
            // drawing in the strip; full-size app windows are judged by rule 2 below.
            guard ht <= screen.safeAreaInsets.top * 3 else { continue }
            let r = CGRect(x: x, y: y, width: wd, height: ht).intersection(strip)
            if !r.isNull, r.width >= strip.width * 0.4, r.height >= 4 { return false }
        }
        // 2. Otherwise the front-most big normal window must start at or below the strip.
        for w in list {                                              // front to back
            guard (w[kCGWindowLayer as String] as? Int) == 0, (w[kCGWindowOwnerPID as String] as? Int) != me,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = b["X"], let y = b["Y"], let wd = b["Width"], let ht = b["Height"], wd >= 200, ht >= 200 else { continue }
            let r = CGRect(x: x, y: y, width: wd, height: ht)
            guard r.intersects(screenCG), r.intersection(screenCG).width >= screenCG.width * 0.5 else { continue }
            return r.minY >= stripBottomCG - 1                       // the front-most big window decides
        }
        return false                                                 // nothing found: stay out of the way
    }

    private var lastReason = ""
    func evaluate() {
        let eligible = eligibleScreens()
        let reason = NSScreen.screens.filter { $0.safeAreaInsets.top > 0 }.map { sc -> String in
            "\(sc.localizedName): fullscreen=\(FullscreenMediaDetector.shared.fullscreenScreens.contains(sc.displayUUID ?? "-")) strip=\(Self.topStripIsEmpty(on: sc)) enabled=\(Defaults[.notchBandEnabled])"
        }.joined(separator: "; ") + " screens=\(FullscreenMediaDetector.shared.fullscreenScreens)"
        if reason != lastReason { lastReason = reason; NSLog("NotchBand evaluate: %@", reason) }   // one line per change
        let keep = Set(eligible.map(\.0))
        for (uuid, entry) in panels where !keep.contains(uuid) {
            entry.left.orderOut(nil); entry.right.orderOut(nil)
            entry.left.close(); entry.right.close()
            panels.removeValue(forKey: uuid)
        }
        for (uuid, screen) in eligible { show(on: screen, uuid: uuid) }
        setActive(!panels.isEmpty)
        updateGlows(eligible)
        // While any notched screen is full screen, re-check every 0.5 s (a title bar that slides into the strip must clear the band at once) (a window can grow into the strip without an
        // app switch). Stops when no screen is full screen.
        let anyFull = !FullscreenMediaDetector.shared.fullscreenScreens.isEmpty && Defaults[.notchBandEnabled]
        if anyFull, layoutTimer == nil {
            layoutTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.evaluate() }
            }
        } else if !anyFull { layoutTimer?.invalidate(); layoutTimer = nil }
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
            let host = NSHostingView(rootView: NotchBandPanelView(store: store, screenUUID: uuid, side: side, width: frame.width, leftWidth: lw, height: height))
            host.frame = CGRect(origin: .zero, size: frame.size)
            // Fixed-size panel: no intrinsic-size/constraint work on every animation tick (that cost ~65 % of a core).
            host.sizingOptions = []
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
                Task { @MainActor in self?.store.reload(); self?.updateGlows() }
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
        if revealed != store.menuBarRevealed { store.menuBarRevealed = revealed; updateGlows() }
    }

    /// The glow window sits over the notch and 32 pt below it, under Boring Notch's own window (statusBar < its level),
    /// click-through. Visible only with the band, a "needs you", and the menu bar not revealed.
    func updateGlows(_ eligible: [(String, NSScreen)]? = nil) {
        let screens = eligible ?? eligibleScreens()
        // the user 12-03, after seeing it live: "Remove the notch glow - I dont like it". Kept off; the code stays so it can
        // come back as a setting if he ever asks.
        let want = false && store.visible && !store.menuBarRevealed && store.projects.contains { $0.state == .needsYou }
        let keep = want ? Set(screens.map(\.0)) : []
        for (uuid, g) in glows where !keep.contains(uuid) { g.view.paused = true; g.panel.orderOut(nil); g.panel.close(); glows.removeValue(forKey: uuid) }
        guard want else { return }
        for (uuid, screen) in screens where glows[uuid] == nil {
            guard let l = screen.auxiliaryTopLeftArea, let r = screen.auxiliaryTopRightArea else { continue }
            let f = screen.frame, h = screen.safeAreaInsets.top
            let notchMinX = f.minX + l.width, notchMaxX = f.maxX - r.width
            let margin: CGFloat = 40, below: CGFloat = 32
            let frame = CGRect(x: notchMinX - margin, y: f.maxY - h - below, width: notchMaxX - notchMinX + 2 * margin, height: h + below)
            let panel = NotchBandPanel(frame: frame)
            let view = NotchBandGlowView(frame: CGRect(origin: .zero, size: frame.size),
                                         notch: CGRect(x: margin, y: 0, width: notchMaxX - notchMinX, height: h))
            panel.contentView = view
            panel.setFrame(frame, display: false)
            panel.orderFrontRegardless()
            view.paused = false
            glows[uuid] = (panel, view)
        }
    }
}
