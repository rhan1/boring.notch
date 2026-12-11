// Unit tests for the band model (notchband-v1 L1 + L2). Unhosted: the app never launches.
// RED proof: run with `TEST_RUNNER_NOTCHBAND_RED=1` and every state test runs against its deliberately wrong mapping
// and must FAIL; without it the same tests run against the real mapping and must PASS. The `…DiscriminatesWrongMapping`
// tests keep that proof in the normal suite.
import XCTest

@MainActor
final class NotchBandModelTests: XCTestCase {
    private let now = NotchBandFixtures.now
    private static let fixtureDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
    private var red: Bool { ProcessInfo.processInfo.environment["NOTCHBAND_RED"] != nil }

    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: Self.fixtureDir.appendingPathComponent("\(name).json"))
    }

    // One deliberately wrong mapping per state, each a plausible bug.
    private static func wrong(_ base: @escaping NotchBandMapping.StateMap, _ patch: [String: NotchBandState]) -> NotchBandMapping.StateMap {
        { status, source in status.flatMap { patch[$0] } ?? base(status, source) }
    }
    private static let wrongNeedsYou = wrong(NotchBandMapping.state, ["waiting": .working, "blocked": .working]) // ignores "needs you"
    private static let wrongWorking: NotchBandMapping.StateMap = { s, src in s == "waiting" ? .needsYou : NotchBandMapping.state(status: s, waitingSource: src) } // pink without evidence
    private static let wrongDone = wrong(NotchBandMapping.state, ["done": .quiet])
    private static let wrongQuiet = wrong(NotchBandMapping.state, ["queued": .working])

    private func project(_ name: String, map: @escaping NotchBandMapping.StateMap = NotchBandMapping.state) throws -> NotchBandProject? {
        NotchBandMapping.projects(from: try fixture(name), fileDate: nil, now: now, stateMap: map).projects.first
    }

    // MARK: state per fixture (GREEN with the real mapping; RED with TEST_RUNNER_NOTCHBAND_RED=1)

    func testNeedsYouFromWaitingOnEvidence() throws {
        let p = try project("state-needs-you", map: red ? Self.wrongNeedsYou : NotchBandMapping.state)
        XCTAssertEqual(p?.state, .needsYou)
        XCTAssertEqual(p?.name, "USAID")
        XCTAssertEqual(p?.task, "v9 pages")
        XCTAssertEqual(p?.done, 1); XCTAssertEqual(p?.total, 2)
    }

    func testNeedsYouFromBlocked() throws {
        XCTAssertEqual(try project("state-needs-you-blocked", map: red ? Self.wrongNeedsYou : NotchBandMapping.state)?.state, .needsYou)
    }

    func testWorkingIgnoresRegistryOnlyWaiting() throws {
        let p = try project("state-working", map: red ? Self.wrongWorking : NotchBandMapping.state)
        XCTAssertEqual(p?.state, .working)
        XCTAssertEqual(p?.done, 1); XCTAssertEqual(p?.total, 2)
    }

    func testDoneWhenEveryRowIsDone() throws {
        let p = try project("state-done", map: red ? Self.wrongDone : NotchBandMapping.state)
        XCTAssertEqual(p?.state, .done)
        XCTAssertEqual(p?.name, "CherryRoad")
    }

    func testQuietWhenIdleQueuedAndDoneMix() throws {
        XCTAssertEqual(try project("state-quiet", map: red ? Self.wrongQuiet : NotchBandMapping.state)?.state, .quiet)
    }

    // MARK: RED kept in the normal suite: every fixture's answer changes under its wrong mapping

    func testEachStateFixtureDiscriminatesWrongMapping() throws {
        let cases: [(String, NotchBandMapping.StateMap, NotchBandState)] = [
            ("state-needs-you", Self.wrongNeedsYou, .needsYou), ("state-needs-you-blocked", Self.wrongNeedsYou, .needsYou),
            ("state-working", Self.wrongWorking, .working), ("state-done", Self.wrongDone, .done),
            ("state-quiet", Self.wrongQuiet, .quiet),
        ]
        for (name, wrongMap, expected) in cases {
            XCTAssertEqual(try project(name)?.state, expected, "GREEN \(name)")
            XCTAssertNotEqual(try project(name, map: wrongMap)?.state, expected, "RED \(name) must fail under the wrong mapping")
        }
    }

    // MARK: vocabulary

    func testEveryArchieStatusIsMapped() {
        let expected: [String: NotchBandState] = [
            "idle": .quiet, "queued": .quiet, "stale": .quiet, "reporting": .working, "working": .working,
            "blocked": .needsYou, "failed": .needsYou, "error": .needsYou, "done": .done,
        ]
        for (status, state) in expected { XCTAssertEqual(NotchBandMapping.state(status: status, waitingSource: nil), state, status) }
        XCTAssertEqual(NotchBandMapping.state(status: "waiting", waitingSource: nil), .quiet)
        for source in ["marker", "question", "page"] {
            XCTAssertEqual(NotchBandMapping.state(status: "waiting", waitingSource: source), .needsYou)
        }
        XCTAssertNil(NotchBandMapping.state(status: "sleeping", waitingSource: nil))
    }

    func testVisibilityCutAndUnknownStatus() throws {
        let r = NotchBandMapping.projects(from: try fixture("visibility"), fileDate: nil, now: now)
        XCTAssertEqual(Set(r.projects.map(\.slug)), ["fresh-idle", "stale-no-stamp", "mystery"])
        XCTAssertEqual(r.unknownStatuses, ["sleeping"])
        XCTAssertEqual(r.projects.first { $0.slug == "mystery" }?.state, .quiet)
    }

    func testStaleSnapshotShowsNothing() throws {
        // generatedAt 09:57:59 is 121 s before `now`.
        XCTAssertTrue(NotchBandMapping.projects(from: try fixture("stale-snapshot"), fileDate: nil, now: now).projects.isEmpty)
        // 119 s → shown.
        XCTAssertEqual(NotchBandMapping.projects(from: try fixture("stale-snapshot"), fileDate: nil, now: now.addingTimeInterval(-2)).projects.count, 1)
        // Missing file / garbage → nothing.
        XCTAssertTrue(NotchBandMapping.projects(from: Data("not json".utf8), fileDate: now, now: now).projects.isEmpty)
    }

    func testDisplayNames() {
        XCTAssertEqual(NotchBandMapping.displayName("usaid"), "USAID")
        XCTAssertEqual(NotchBandMapping.displayName("cherryroad"), "CherryRoad")
        XCTAssertEqual(NotchBandMapping.displayName("limpar-state-match"), "Limpar")
        XCTAssertEqual(NotchBandMapping.displayName("env-settings"), "Env Settings")
        XCTAssertEqual(NotchBandMapping.displayName("gfn-wifi-danang"), "GFN Wi-Fi")
        XCTAssertEqual(NotchBandMapping.displayName("antenna"), "Antenna")
        XCTAssertEqual(NotchBandMapping.displayName("boring-notch"), "Boring Notch")
    }

    func testZeroTasksHasNoCount() throws {
        let data = Data(#"{"generatedAt":"2026-12-03T10:00:00Z","agents":[{"name":"a","project":"x","status":"working","role":"conversation","task":"t"}]}"#.utf8)
        let p = NotchBandMapping.projects(from: data, fileDate: nil, now: now).projects.first
        XCTAssertNil(p?.done); XCTAssertNil(p?.total); XCTAssertEqual(p?.task, "t")
    }

    // MARK: render fixture + layout

    func testRenderFixtureLayout() throws {
        let snapshot = try JSONDecoder().decode(NotchBandSnapshot.self, from: Data(NotchBandFixtures.render.utf8))
        let projects = NotchBandMapping.projects(from: snapshot, fileDate: nil, now: now).projects
        XCTAssertEqual(projects.map(\.slug), ["usaid", "antenna", "env-settings", "cherryroad", "archie", "me-grants"])
        let tracker = NotchBandFocusTracker { NotchBandFixtures.transcriptDates[$0] }
        let focus = tracker.focus(snapshot: snapshot, projects: projects, now: now)
        XCTAssertEqual(focus, "antenna")
        let layout = NotchBandLayout.make(projects: projects, focusSlug: focus)
        XCTAssertEqual(layout.focused?.name, "Antenna")
        XCTAssertEqual(layout.chip?.name, "USAID")
        XCTAssertEqual(layout.left.map(\.name), ["CherryRoad", "Archie", "ME Grants", "Env Settings"])   // 12-04: idle, then working
        XCTAssertEqual(layout.overflow, 0)
    }

    func testOverflowDropsQuietestOldestFirst() throws {
        let snapshot = try JSONDecoder().decode(NotchBandSnapshot.self, from: Data(NotchBandFixtures.render.utf8))
        let projects = NotchBandMapping.projects(from: snapshot, fileDate: nil, now: now).projects
        let layout = NotchBandLayout.make(projects: projects, focusSlug: "antenna", available: 300, spacing: 10,
                                          widthOf: { _ in 80 }, chipWidth: { _ in 100 }, plusWidth: { _ in 20 })
        // chip 100 + 2 × 80 + "+2" 20 + 3 gaps = 310 > 300 → 1 left; 100 + 80 + 20 + 20 = 220 fits.
        XCTAssertEqual(layout.left.map(\.slug), ["env-settings"])
        XCTAssertEqual(layout.overflow, 3)
    }

    func testNoNeedsYouMeansNoChip() {
        let p = NotchBandProject(slug: "a", name: "A", state: .working, lastActive: now, sessions: [])
        let q = NotchBandProject(slug: "b", name: "B", state: .quiet, lastActive: now, sessions: [])
        let layout = NotchBandLayout.make(projects: [p, q], focusSlug: "b")
        XCTAssertNil(layout.chip); XCTAssertEqual(layout.focused?.slug, "b"); XCTAssertEqual(layout.left.map(\.slug), ["a"])
    }

    // MARK: L2 focus

    func testFocusMovesWhenASessionStartsWorking() throws {
        func snap(_ rows: [(String, String, String)]) -> NotchBandSnapshot {
            NotchBandSnapshot(generatedAt: nil, agents: rows.map {
                NotchBandAgent(name: $0.0, project: $0.1, status: $0.2, role: "conversation")
            })
        }
        let tracker = NotchBandFocusTracker { ["a": self.now.addingTimeInterval(-10), "b": self.now.addingTimeInterval(-500)][$0] }
        let projects = ["x", "y"].map { NotchBandProject(slug: $0, name: $0, state: .working, lastActive: now, sessions: []) }
        XCTAssertEqual(tracker.focus(snapshot: snap([("a", "x", "working"), ("b", "y", "idle")]), projects: projects, now: now), "x")
        // Still the newest transcript while b stays idle.
        XCTAssertEqual(tracker.focus(snapshot: snap([("a", "x", "working"), ("b", "y", "idle")]), projects: projects, now: now.addingTimeInterval(5)), "x")
        // the user types into b: it goes idle → working.
        XCTAssertEqual(tracker.focus(snapshot: snap([("a", "x", "working"), ("b", "y", "working")]), projects: projects, now: now.addingTimeInterval(10)), "y")
        // a keeps working (no new turn start) → focus stays on y.
        XCTAssertEqual(tracker.focus(snapshot: snap([("a", "x", "working"), ("b", "y", "working")]), projects: projects, now: now.addingTimeInterval(20)), "y")
    }

    func testFocusFallsBackToMostUrgentProject() {
        let tracker = NotchBandFocusTracker { _ in nil }
        let p = [NotchBandProject(slug: "n", name: "N", state: .needsYou, lastActive: now, sessions: [])]
        XCTAssertEqual(tracker.focus(snapshot: NotchBandSnapshot(generatedAt: nil, agents: []), projects: p, now: now), "n")
    }

    // MARK: prompt focus (12-03 live: the right side follows the session that got the last prompt)

    private func tempClaudeDir() throws -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("nb-\(UUID().uuidString)")
        for sub in ["sessions", "run-status/tabs", "tasks/sess-B"] {
            try FileManager.default.createDirectory(at: d.appendingPathComponent(sub), withIntermediateDirectories: true)
        }
        let ms = Int(now.timeIntervalSince1970 * 1000)
        let history = "{\"display\":\"x\",\"sessionId\":\"sess-A\",\"timestamp\":\(ms - 60_000)}\n{\"display\":\"y\",\"sessionId\":\"sess-B\",\"timestamp\":\(ms - 5_000)}\n"
        try history.write(to: d.appendingPathComponent("history.jsonl"), atomically: true, encoding: .utf8)
        try "{\"pid\":4242,\"sessionId\":\"sess-B\"}".write(to: d.appendingPathComponent("sessions/4242.json"), atomically: true, encoding: .utf8)
        try "4242".write(to: d.appendingPathComponent("run-status/tabs/env-x.pid"), atomically: true, encoding: .utf8)
        try "4242 Mon\ntty\nenv-settings\n".write(to: d.appendingPathComponent("run-status/tabs/env-x.identity"), atomically: true, encoding: .utf8)
        try "{\"subject\":\"a\",\"status\":\"completed\"}".write(to: d.appendingPathComponent("tasks/sess-B/1.json"), atomically: true, encoding: .utf8)
        try "{\"subject\":\"b\",\"activeForm\":\"Building the band\",\"status\":\"in_progress\"}".write(to: d.appendingPathComponent("tasks/sess-B/2.json"), atomically: true, encoding: .utf8)
        return d
    }

    func testPromptFocusFollowsTheLastPromptsDeclaredProject() throws {
        let d = try tempClaudeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let snap = NotchBandSnapshot(generatedAt: nil, agents: [NotchBandAgent(name: "sess-A", project: "archie", status: "working", role: "conversation")])
        let archie = NotchBandProject(slug: "archie", name: "Archie", state: .working, task: nil, done: nil, total: nil, lastActive: now, sessions: ["sess-A"])
        let r = try XCTUnwrap(NotchBandPromptFocus.resolve(snapshot: snap, projects: [archie], claudeDir: d, now: now, transcriptDate: { _ in nil }))
        XCTAssertEqual(r.slug, "env-settings")                       // RED: the old inference picks "archie"
        XCTAssertEqual(r.extra?.name, "Env Settings")
        XCTAssertEqual(r.extra?.done, 1); XCTAssertEqual(r.extra?.total, 2)
        XCTAssertEqual(r.extra?.task, "Building the band")
        XCTAssertEqual(r.extra?.state, .working)
    }

    func testPromptFocusUsesTheSnapshotRowWhenTheSessionIsListed() throws {
        let d = try tempClaudeDir(); defer { try? FileManager.default.removeItem(at: d) }
        let snap = NotchBandSnapshot(generatedAt: nil, agents: [NotchBandAgent(name: "sess-B", project: "antenna", status: "working", role: "conversation")])
        let antenna = NotchBandProject(slug: "antenna", name: "Antenna", state: .working, task: nil, done: nil, total: nil, lastActive: now, sessions: ["sess-B"])
        let r = try XCTUnwrap(NotchBandPromptFocus.resolve(snapshot: snap, projects: [antenna], claudeDir: d, now: now, transcriptDate: { _ in nil }))
        XCTAssertEqual(r.slug, "antenna"); XCTAssertNil(r.extra)
    }

    /// the user 12-12: "can we extend the idle bar closer to the notch?" — the strip runs to 11 pt from the notch and pulls
    /// back from under a widened notch (Archie's wings, a notice, music, battery, the open notch).
    func testIdleStripRunsToTheNotchAndPullsBack() {
        typealias K = NotchBandTokens
        func end(_ cols: Int) -> CGFloat { K.stripPadding + CGFloat(cols) * (K.swarmSquare + K.swarmGap) - K.swarmGap }
        let bare = K.idleColumns(panelWidth: 790, notchReach: 0)
        XCTAssertEqual(bare.total, 64); XCTAssertEqual(bare.shown, 64)             // was 55: 119 pt short of the notch
        XCTAssertEqual(790 - end(bare.shown), 11)
        let wings = K.idleColumns(panelWidth: 790, notchReach: 90)                  // Archie's wings
        XCTAssertEqual(wings.total, 64); XCTAssertEqual(wings.shown, 55)           // the pre-12-12 strip while he dictates
        for reach in stride(from: CGFloat(0), through: 400, by: 7) {               // never under the notch surface
            let s = K.idleColumns(panelWidth: 790, notchReach: reach)
            if reach > 0.5 { XCTAssertGreaterThanOrEqual(790 - reach - end(s.shown), K.idleReachMargin, "reach \(reach)") }
            XCTAssertLessThanOrEqual(s.shown, s.total)
        }
        XCTAssertEqual(K.idleColumns(panelWidth: 790, notchReach: 352).shown, 33)   // battery notice (924 pt chin)
        XCTAssertEqual(K.idleColumns(panelWidth: 790, notchReach: 2000).shown, 0)
    }

    func testIdleOnlyWhenNothingWorksOrWaits() {
        func p(_ s: String, _ st: NotchBandState) -> NotchBandProject { NotchBandProject(slug: s, name: s, state: st, task: nil, done: nil, total: nil, lastActive: now, sessions: []) }
        XCTAssertTrue(NotchBandLayout.make(projects: [p("a", .quiet), p("b", .done)], focusSlug: "a").idle)
        XCTAssertFalse(NotchBandLayout.make(projects: [p("a", .quiet), p("b", .working)], focusSlug: "a").idle)
        XCTAssertFalse(NotchBandLayout.make(projects: [p("a", .needsYou)], focusSlug: nil).idle)
        XCTAssertTrue(NotchBandLayout.make(projects: [], focusSlug: nil).idle)
    }

    // MARK: run alerts (12-03 review item 6)

    func testAlertsShowRecentDoneAndEveryStallNewestProblemsFirst() throws {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("nb-chains-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: d) }
        let t = now.timeIntervalSince1970
        func chain(_ n: String, _ st: String, _ ago: Double) throws {
            try "{\"name\":\"\(n)\",\"state\":\"\(st)\",\"updated\":\(t - ago)}".write(to: d.appendingPathComponent("\(n).json"), atomically: true, encoding: .utf8)
        }
        try chain("old-done", "done", 3600); try chain("new-done", "done", 60); try chain("stuck", "stalled", 900); try chain("busy", "running", 10)
        let a = NotchBandAlerts.load(chainsDir: d, now: now)
        XCTAssertEqual(a.map(\.name), ["stuck", "new-done"])          // a done job older than 10 min is gone; running never shows
        XCTAssertEqual(a.first?.kind, .stalled)
    }


    // MARK: next-call countdown + recent sessions (12-03 ideas page item 3; live round 4)

    func testCallCountdownWindowAndVideoLinks() {
        let c = NotchBandCall(title: "Weekly sync", start: now.addingTimeInterval(8 * 60))
        XCTAssertEqual(c.label(now: now), "8 min")
        XCTAssertEqual(NotchBandCall(title: "x", start: now.addingTimeInterval(16 * 60)).label(now: now), "16 min")  // 12-04: all day
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        let noon = utc.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 12))!
        XCTAssertEqual(NotchBandCall(title: "x", start: noon.addingTimeInterval(3 * 3600)).label(now: noon, calendar: utc)?.hasPrefix("at "), false)   // 12-07: just the time
        XCTAssertNil(NotchBandCall(title: "x", start: noon.addingTimeInterval(14 * 3600)).label(now: noon, calendar: utc))  // tomorrow
        XCTAssertEqual(NotchBandCall(title: "x", start: now.addingTimeInterval(-60)).label(now: now), "Now")
        XCTAssertNil(NotchBandCall(title: "x", start: now.addingTimeInterval(-11 * 60)).label(now: now))  // long started
        XCTAssertTrue(NotchBandCall.hasVideoLink(url: nil, location: "https://us02web.zoom.us/j/123", notes: nil))
        XCTAssertTrue(NotchBandCall.hasVideoLink(url: URL(string: "https://meet.google.com/abc"), location: nil, notes: nil))
        XCTAssertFalse(NotchBandCall.hasVideoLink(url: nil, location: "Office 4B", notes: "bring slides"))
    }

    func testPickPrefersTheUpcomingEventOverOneAlreadyRunning() {
        let running = NotchBandCall(title: "Payroll", start: now.addingTimeInterval(-9 * 60))
        let next = NotchBandCall(title: "Call Cook County Jury", start: now.addingTimeInterval(5 * 60))
        let later = NotchBandCall(title: "Later", start: now.addingTimeInterval(12 * 60))
        let outside = NotchBandCall(title: "Tomorrow", start: now.addingTimeInterval(30 * 3600))
        XCTAssertEqual(NotchBandCall.pick([running, later, next, outside], now: now), next)
        XCTAssertEqual(NotchBandCall.pick([running, outside], now: now), running)
        XCTAssertNil(NotchBandCall.pick([outside], now: now))
    }

    func testRecentSessionsStayOnTheBandEvenWhenTheSnapshotOmitsThem() throws {
        let d = try tempClaudeDir(); defer { try? FileManager.default.removeItem(at: d) }
        // sess-B (env-settings, not on the snapshot) was prompted 5 s ago; sess-A (archie) 60 s ago, so archie is NOT the
        // focus — but now make archie the LAST prompt and check env-settings still stays on the band.
        let ms = Int(now.timeIntervalSince1970 * 1000)
        let history = "{\"sessionId\":\"sess-B\",\"timestamp\":\(ms - 60_000)}\n{\"sessionId\":\"sess-A\",\"timestamp\":\(ms - 5_000)}\n"
        try history.write(to: d.appendingPathComponent("history.jsonl"), atomically: true, encoding: .utf8)
        let snap = NotchBandSnapshot(generatedAt: nil, agents: [NotchBandAgent(name: "sess-A", project: "archie", status: "working", role: "conversation")])
        let archie = NotchBandProject(slug: "archie", name: "Archie", state: .working, task: nil, done: nil, total: nil, lastActive: now, sessions: ["sess-A"])
        let r = NotchBandPromptFocus.supplement(snapshot: snap, projects: [archie], claudeDir: d, now: now, transcriptDate: { _ in nil })
        XCTAssertEqual(r.focus, "archie")
        XCTAssertEqual(r.extras.map(\.slug), ["env-settings"])     // RED before round 4: [] (the session vanished)
    }

    func testAnOpenUnansweredReviewPageMakesItsProjectNeedYou() throws {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("nb-pages-\(UUID().uuidString)")
        let open = d.appendingPathComponent("cherryroad-review-1203"), answered = d.appendingPathComponent("antenna-guide-1202")
        for x in [open, answered] { try FileManager.default.createDirectory(at: x, withIntermediateDirectories: true) }
        defer { try? FileManager.default.removeItem(at: d) }
        try "{\"done\":true,\"batch\":true}\n".write(to: answered.appendingPathComponent("comments.jsonl"), atomically: true, encoding: .utf8)
        let stack = d.appendingPathComponent("stack")
        try "-\t-\t-\thttps://x\n101\tu\t\(open.path)\thttp://l/1\n102\tu\t\(answered.path)\thttp://l/2\n103\tu\t\(d.appendingPathComponent("usaid-next").path)\thttp://l/3\n"
            .write(to: stack, atomically: true, encoding: .utf8)
        let w = NotchBandOpenPages.waitingSlugs(stackURL: stack, slugs: ["cherryroad", "antenna", "usaid"], isAlive: { $0 != 103 })
        XCTAssertEqual(w, ["cherryroad"])        // antenna answered; usaid's window is gone
    }

    func testAnUnansweredDockedPageStaysNeedsYouUntilSendHisTurnOrTheSessionEnds() throws {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("nb-docks-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: d) }
        let fm = FileManager.default
        for sub in ["run-status/review-docks", "sessions", "plans"] { try fm.createDirectory(at: d.appendingPathComponent(sub), withIntermediateDirectories: true) }
        let docked = "2026-12-03T04:32:00Z"
        func dock(_ sid: String, pid: Int, page: String, done: String? = nil, alive: Bool = true) throws {
            let dir = d.appendingPathComponent("plans/\(page)"); try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            if let done { try "{\"ts\":\"\(done)\",\"done\":true}\n".write(to: dir.appendingPathComponent("comments.jsonl"), atomically: true, encoding: .utf8) }
            try "{\"sessionId\":\"\(sid)\",\"pid\":\(pid),\"page_dir\":\"\(dir.path)\",\"docked_at\":\"\(docked)\"}"
                .write(to: d.appendingPathComponent("run-status/review-docks/\(sid).json"), atomically: true, encoding: .utf8)
            try "{\"pid\":\(pid),\"sessionId\":\"\(alive ? sid : "someone-else")\"}"
                .write(to: d.appendingPathComponent("sessions/\(pid).json"), atomically: true, encoding: .utf8)
        }
        try dock("s-cherry", pid: 11, page: "cherryroad-review-1203")                           // waiting → pink
        try dock("s-antenna", pid: 12, page: "antenna-guide-1203", done: "2026-12-03T05:00:00.000Z") // Send after dock
        try dock("s-usaid", pid: 13, page: "usaid-next-1203")                                   // he typed after dock
        try dock("s-politrace", pid: 14, page: "politrace-r5-1203", alive: false)               // pid reused by another session
        try dock("s-archie", pid: 15, page: "archie-r1-1203")                                   // session exited
        let after = Date(timeIntervalSince1970: 1_796_272_000 + 3600).timeIntervalSince1970 * 1000      // 05:xx UTC
        try "{\"sessionId\":\"s-usaid\",\"timestamp\":\(after)}\n{\"sessionId\":\"s-cherry\",\"timestamp\":1796240000000}\n"
            .write(to: d.appendingPathComponent("history.jsonl"), atomically: true, encoding: .utf8)
        let w = NotchBandOpenPages.waitingFromDocks(claudeDir: d, slugs: ["cherryroad", "antenna", "usaid", "politrace", "archie"],
                                                    isAlive: { $0 != 15 })
        XCTAssertEqual(Set(w.keys), ["cherryroad"])   // RED before 12-03 22:3x: a closed page window dropped CherryRoad's pink
        // A page whose folder name is not the project's: it belongs to the session that docked it (Env Settings, 12-03 23:0x).
        try dock("s-env", pid: 16, page: "notchband-r6-1203")
        let w2 = NotchBandOpenPages.waitingFromDocks(claudeDir: d, slugs: ["cherryroad", "env-settings"], isAlive: { $0 != 15 },
                                                     projectOf: { $0 == "s-env" ? "env-settings" : nil })
        XCTAssertEqual(Set(w2.keys), ["cherryroad", "env-settings"])   // RED before 23:0x: env-settings missing
    }

    func testEveryProjectThatNeedsYouGetsAChipOldestWaitFirstIncludingTheCurrentOne() {
        let t0 = now.addingTimeInterval(-18 * 3600), t1 = now.addingTimeInterval(-600)
        let cherry = NotchBandProject(slug: "cherryroad", name: "CherryRoad", state: .needsYou, lastActive: now.addingTimeInterval(-60),
                                      sessions: [], waitingSince: t0, waitingFor: "review page")
        let env = NotchBandProject(slug: "env-settings", name: "Env Settings", state: .needsYou, lastActive: now,
                                   sessions: [], waitingSince: t1, waitingFor: "review page")
        let archie = NotchBandProject(slug: "archie", name: "Archie", state: .working, lastActive: now, sessions: [])
        let layout = NotchBandLayout.make(projects: [env, archie, cherry], focusSlug: "env-settings")
        XCTAssertEqual(layout.chips.map(\.slug), ["cherryroad", "env-settings"])   // RED before 23:0x: one chip; env as focus
        XCTAssertNil(layout.focused)
        XCTAssertEqual(layout.left.map(\.slug), ["archie"])
    }

    func testLoadSquaresAndTheSamplerReadsTheMac() {
        XCTAssertEqual(NotchBandLoad.lit(0), 0); XCTAssertEqual(NotchBandLoad.lit(44), 4); XCTAssertEqual(NotchBandLoad.lit(96), 10)
        XCTAssertEqual(NotchBandLoad.lit(130), 10)
        let s = NotchBandLoadSampler()
        XCTAssertNil(s.sample())                         // first read: no CPU delta yet
        Thread.sleep(forTimeInterval: 0.3)
        let l = s.sample()
        XCTAssertNotNil(l)
        XCTAssert((0...100).contains(l!.cpu) && (0...100).contains(l!.mem), "\(String(describing: l))")
    }

    func testTheChipNamesWhatItWaitsOn() {
        XCTAssertEqual(NotchBandMapping.waitingReason(status: "waiting", source: "page"), "review page")
        XCTAssertEqual(NotchBandMapping.waitingReason(status: "waiting", source: "question"), "question")
        XCTAssertEqual(NotchBandMapping.waitingReason(status: "waiting", source: "marker"), "your reply")
        XCTAssertEqual(NotchBandMapping.waitingReason(status: "blocked", source: nil), "blocked")
        XCTAssertEqual(NotchBandMapping.waitingReason(status: "failed", source: nil), "failed")
        XCTAssertNil(NotchBandMapping.waitingReason(status: "working", source: nil))
    }

    func testTheCurrentProjectFollowsTheOrderIdleBeforeWorking() {
        let env = NotchBandProject(slug: "env-settings", name: "Env Settings", state: .quiet, lastActive: now, sessions: [])
        let antenna = NotchBandProject(slug: "antenna", name: "Antenna", state: .working, lastActive: now, sessions: [])
        let archie = NotchBandProject(slug: "archie", name: "Archie", state: .working, lastActive: now, sessions: [])
        let usaid = NotchBandProject(slug: "usaid", name: "USAID", state: .quiet, lastActive: now.addingTimeInterval(-60), sessions: [])
        let idle = NotchBandLayout.make(projects: [antenna, archie, env, usaid], focusSlug: "env-settings")
        XCTAssertEqual(idle.left.map(\.slug), ["usaid", "antenna", "archie"])
        XCTAssertEqual(idle.focusedAt, 1)     // USAID, Env Settings, Antenna, Archie — RED before 12-04: always last (3)
        var busy = env; busy.state = .working
        XCTAssertEqual(NotchBandLayout.make(projects: [antenna, archie, busy, usaid], focusSlug: "env-settings").focusedAt, 3)
    }

    func testJobPillsNameTheJobNotJustTheProject() {
        let known = ["archie", "antenna", "env-settings"]
        func n(_ s: String) -> String { NotchBandAlert(name: s, kind: .done, at: now).shortName(knownSlugs: known) }
        XCTAssertEqual(n("archie-62825-lanes"), "Archie-lanes")     // RED before 12-04 late: "Archie"
        XCTAssertEqual(n("antenna-v5"), "Antenna-v5")
        XCTAssertEqual(n("archie-62825"), "Archie-62825")
        XCTAssertEqual(n("codex-work-boss"), "Codex-work-boss")
        let two = NotchBandAlert.shortened([NotchBandAlert(name: "archie-62825-lanes", kind: .done, at: now),
                                            NotchBandAlert(name: "archie-62824-lanes", kind: .done, at: now)], knownSlugs: known)
        XCTAssertEqual(two.map(\.name), ["Archie-lanes"])
    }

    func testAFinishedProjectStaysGreenForTwentyMinutesThenGoesIdle() {
        XCTAssertEqual(NotchBandMapping.settled(.quiet, finishedAt: now.addingTimeInterval(-5 * 60), now: now), .done)
        XCTAssertEqual(NotchBandMapping.settled(.quiet, finishedAt: now.addingTimeInterval(-21 * 60), now: now), .quiet)
        XCTAssertEqual(NotchBandMapping.settled(.done, finishedAt: now.addingTimeInterval(-40 * 60), now: now), .quiet)
        XCTAssertEqual(NotchBandMapping.settled(.working, finishedAt: now.addingTimeInterval(-40 * 60), now: now), .working)
        XCTAssertEqual(NotchBandMapping.settled(.needsYou, finishedAt: now, now: now), .needsYou)
    }
}
