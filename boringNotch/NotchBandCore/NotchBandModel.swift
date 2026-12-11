// NotchBandModel.swift — the data behind the full-screen band (notchband-v1 L1 + L2).
// Foundation only: compiled into the app AND the unhosted `boringNotchTests` bundle, so the tests never launch the app.
// Source: `~/.claude/run-status/archie-snapshot.json`, written by the Archie app every few seconds.
import Foundation

/// Geometry of the idle colour strip (pure, so the unhosted tests cover it; NotchBandTokens reads these values).
/// the user 12-12: "can we extend the idle bar closer to the notch?" — the strip runs up to `notchGap` from the notch, and
/// while the notch surface is wider than the bare notch (Archie wings, a notice, music, battery, the open notch) the
/// squares under it plus `reachMargin` are hidden: the 24 pt that used to sit between the strip and a 90 pt wing.
enum NotchBandIdleStrip {
    static let square: CGFloat = 9, gap: CGFloat = 3, padding: CGFloat = 14, minCols = 30
    static let notchGap: CGFloat = 10, reachMargin: CGFloat = 24
    /// For a left strip `panelWidth` wide whose notch surface reaches `notchReach` pt into it: `total` squares are laid
    /// out, the first `shown` are visible.
    static func columns(panelWidth: CGFloat, notchReach: CGFloat) -> (total: Int, shown: Int) {
        func fit(_ limit: CGFloat) -> Int { max(0, Int((limit - padding + gap) / (square + gap))) }
        let total = max(minCols, fit(panelWidth - notchGap))
        return (total, notchReach > 0.5 ? min(total, fit(panelWidth - notchReach - reachMargin)) : total)
    }
    /// Right edge of the last of `cols` squares, measured from the strip's left edge.
    static func end(_ cols: Int) -> CGFloat { padding + CGFloat(cols) * (square + gap) - gap }
}

/// The four states a project's three squares can show, in precedence order (higher wins).
enum NotchBandState: Int, Comparable, CaseIterable, Sendable {
    case quiet = 0, done = 1, working = 2, needsYou = 3
    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

/// One `agents[]` row of the Archie snapshot. Every field is optional so an unexpected row never drops the file.
struct NotchBandAgent: Decodable, Equatable, Sendable {
    var name: String?
    var project: String?
    var status: String?
    var kind: String?
    var role: String?
    var task: String?
    var shortTask: String?
    var taskSegments: [String]?
    var updated: String?
    var idleSince: String?
    var waitingSource: String?
}

struct NotchBandSnapshot: Decodable, Sendable {
    var generatedAt: String?
    var agents: [NotchBandAgent]
}

struct NotchBandProject: Equatable, Identifiable, Sendable {
    var slug: String
    var name: String
    var state: NotchBandState
    var task: String?
    var done: Int?
    var total: Int?
    var lastActive: Date
    var sessions: [String]
    /// The task shown is the last FINISHED one (no task open): drawn dimmed (the user 12-03 review, item 4).
    var taskIsDone: Bool = false
    /// When it started waiting on the user (a review page's dock time); chips are ordered by this, oldest first.
    var waitingSince: Date? = nil
    /// What it is waiting on, in a word or two ("review page"); shown after "needs you".
    var waitingFor: String? = nil
    /// Tasks in progress (the dim segments of the progress bar).
    var active: Int? = nil
    var id: String { slug }
}

enum NotchBandMapping {
    /// An idle (or stale) row counts only while its last turn ended within this window (the user's "idle for more than 30 min" cut).
    static let liveIdleWindow: TimeInterval = 30 * 60
    /// the user 12-04: "once something finishes, we keep them all three squares, and then … after 15, 20, 30 minutes, we
    /// turn it into the idle color" → a project that stopped working shows green "done" for this long, then idle.
    static let justFinishedWindow: TimeInterval = 20 * 60
    static func settled(_ s: NotchBandState, finishedAt: Date, now: Date) -> NotchBandState {
        guard s == .quiet || s == .done else { return s }
        return now.timeIntervalSince(finishedAt) <= justFinishedWindow ? .done : .quiet
    }
    /// Snapshot older than this → Archie is not running; no projects are shown.
    static let staleSnapshotAge: TimeInterval = 120

    /// Archie's full status vocabulary (ArchieMac/UI/Model.swift `AgentState` + the decoder's `error` alias) → band state.
    /// `waiting` is pink only on evidence (`waitingSource`: marker / question / page), the same rule Archie uses
    /// (`AgentStatus.isWaitingForRaza`); a registry-only `waiting` is often a local dialog such as `/config`.
    /// The word or two the pink chip shows for an Archie row that needs the user.
    static func waitingReason(status: String?, source: String?) -> String? {
        switch status {
        case "blocked": return "blocked"
        case "failed", "error": return "failed"
        case "waiting":
            switch source {
            case "page": return "review page"
            case "question": return "question"
            default: return "your reply"
            }
        default: return nil
        }
    }
    static func state(status: String?, waitingSource: String?) -> NotchBandState? {
        switch status {
        case "waiting": return waitingSource == nil ? .quiet : .needsYou
        case "blocked", "failed", "error": return .needsYou
        case "working", "reporting": return .working
        case "done": return .done
        case "idle", "queued", "stale": return .quiet
        default: return nil // unknown → caller treats as quiet and lists it
        }
    }

    static let displayOverrides: [String: String] = [
        "usaid": "USAID", "cherryroad": "CherryRoad", "limpar-state-match": "Limpar",
        "env-settings": "Env Settings", "gfn-wifi-danang": "GFN Wi-Fi",
        "me-grants": "ME Grants", // added by the manager: the approved render's fixture name
    ]

    static func displayName(_ slug: String) -> String {
        if let name = displayOverrides[slug] { return name }
        return slug.split(whereSeparator: { $0 == "-" || $0 == "_" || $0 == " " })
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
            .joined(separator: " ")
    }

    static func parseDate(_ string: String?) -> Date? {
        guard let string else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: string) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: string)
    }

    /// Whether a row keeps its project on the band.
    static func isLive(_ agent: NotchBandAgent, now: Date) -> Bool {
        guard let status = agent.status else { return false }
        guard status == "idle" || status == "stale" else { return true }
        guard let since = parseDate(agent.idleSince) else { return status == "stale" }
        return now.timeIntervalSince(since) <= liveIdleWindow
    }

    struct Result: Equatable {
        var projects: [NotchBandProject]
        var unknownStatuses: [String]
    }

    /// Snapshot → projects. `fileDate` is the file's mtime, used when `generatedAt` is missing.
    typealias StateMap = (_ status: String?, _ waitingSource: String?) -> NotchBandState?

    static func projects(from data: Data, fileDate: Date?, now: Date, stateMap: StateMap = state) -> Result {
        guard let snapshot = try? JSONDecoder().decode(NotchBandSnapshot.self, from: data) else {
            return Result(projects: [], unknownStatuses: [])
        }
        return projects(from: snapshot, fileDate: fileDate, now: now, stateMap: stateMap)
    }

    /// `stateMap` is injectable only so the tests can prove each fixture fails against a wrong mapping (RED).
    static func projects(from snapshot: NotchBandSnapshot, fileDate: Date?, now: Date, stateMap: StateMap = state) -> Result {
        guard let stamp = parseDate(snapshot.generatedAt) ?? fileDate,
              now.timeIntervalSince(stamp) <= staleSnapshotAge else { return Result(projects: [], unknownStatuses: []) }
        var unknown = Set<String>()
        var groups: [String: [NotchBandAgent]] = [:]
        for agent in snapshot.agents {
            guard let project = agent.project, !project.isEmpty, isLive(agent, now: now) else { continue }
            groups[project, default: []].append(agent)
        }
        var projects: [NotchBandProject] = []
        for (slug, agents) in groups {
            func rowState(_ a: NotchBandAgent) -> NotchBandState {
                if let s = stateMap(a.status, a.waitingSource) { return s }
                unknown.insert(a.status ?? "<nil>")
                return .quiet
            }
            let states = agents.map(rowState)
            let projectState: NotchBandState =
                states.contains(.needsYou) ? .needsYou :
                states.contains(.working) ? .working :
                states.allSatisfy({ $0 == .done }) ? .done : .quiet
            // The row that speaks for the project: its conversation session (most urgent, then the one with a task
            // list); a project with no live conversation row falls back to its most urgent row of any kind.
            let ranked = agents.enumerated().sorted { l, r in
                let ls = states[l.offset], rs = states[r.offset]
                if ls != rs { return ls > rs }
                let lt = (l.element.taskSegments?.isEmpty == false), rt = (r.element.taskSegments?.isEmpty == false)
                if lt != rt { return lt }
                return l.offset < r.offset
            }.map(\.element)
            let lead = ranked.first(where: { $0.role == "conversation" }) ?? ranked.first!
            let segments = lead.taskSegments ?? []
            let task = [lead.shortTask, lead.task].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty }
            let lastActive = agents.compactMap { a -> Date? in
                if a.status == "idle" || a.status == "stale" { return parseDate(a.idleSince) }
                return parseDate(a.updated) ?? stamp
            }.max() ?? .distantPast
            // What it waits on, from the row that needs you (the user 12-04: the chip names the reason, not "needs you").
            let why = zip(agents, states).first { $0.1 == .needsYou }.map { waitingReason(status: $0.0.status, source: $0.0.waitingSource) } ?? nil
            projects.append(NotchBandProject(
                slug: slug, name: displayName(slug), state: projectState, task: task,
                done: segments.isEmpty ? nil : segments.filter { $0 == "completed" }.count,
                total: segments.isEmpty ? nil : segments.count,
                lastActive: lastActive, sessions: agents.compactMap(\.name), waitingFor: why,
                active: segments.isEmpty ? nil : segments.filter { $0 == "inProgress" }.count))
        }
        projects.sort(by: urgencyOrder)
        return Result(projects: projects, unknownStatuses: unknown.sorted())
    }

    /// Most urgent first, then most recently active, then slug (stable).
    static func urgencyOrder(_ l: NotchBandProject, _ r: NotchBandProject) -> Bool {
        if l.state != r.state { return l.state > r.state }
        if l.lastActive != r.lastActive { return l.lastActive > r.lastActive }
        return l.slug < r.slug
    }
}

// MARK: - L2 focus

/// Warp exposes no API for the front tab, so the focused project is inferred.
/// Rule: each conversation session gets a "user active" time — seeded on first sight from its transcript's mtime
/// (`~/.claude/projects/*/<session>.jsonl`, mtime only, never the content) or else its `idleSince`, then moved to
/// `now` whenever the band SEES it go from not-working to working (a turn starts only on a user message).
/// The focused project is the one whose session has the latest user-active time. No conversation session → the
/// most urgent, most recently active project.
/// Known failure: a message typed into a session that is already working does not move the focus, and at launch a
/// busy background session's transcript can be newer than the one the user is reading.
@MainActor
final class NotchBandFocusTracker {
    private var userActive: [String: Date] = [:]
    private var lastStatus: [String: String] = [:]
    private let transcriptDate: (String) -> Date?

    init(transcriptDate: @escaping (String) -> Date?) { self.transcriptDate = transcriptDate }

    func focus(snapshot: NotchBandSnapshot, projects: [NotchBandProject], now: Date) -> String? {
        let shown = Set(projects.map(\.slug))
        var best: (date: Date, slug: String)?
        for agent in snapshot.agents where agent.role == "conversation" {
            guard let name = agent.name, let slug = agent.project, let status = agent.status else { continue }
            if userActive[name] == nil {
                userActive[name] = transcriptDate(name) ?? NotchBandMapping.parseDate(agent.idleSince) ?? .distantPast
            } else if status == "working", let previous = lastStatus[name], previous != "working", previous != "reporting" {
                userActive[name] = now
            }
            lastStatus[name] = status
            guard shown.contains(slug), let date = userActive[name] else { continue }
            if best == nil || date > best!.date { best = (date, slug) }
        }
        return best?.slug ?? projects.first?.slug
    }

    /// Finds `<session>.jsonl` under `~/.claude/projects/*/` and returns its mtime (paths cached per session).
    static func transcriptLookup(root: URL) -> (String) -> Date? {
        var cache: [String: URL] = [:]
        return { session in
            let fm = FileManager.default
            if let url = cache[session], let d = (try? fm.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date { return d }
            guard let dirs = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return nil }
            for dir in dirs {
                let url = dir.appendingPathComponent("\(session).jsonl")
                if let d = (try? fm.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date {
                    cache[session] = url
                    return d
                }
            }
            return nil
        }
    }
}

// MARK: - Prompt focus (the user 12-03 live: "the project that I'm currently in")

/// The project the user is in = the session that received his LAST prompt. Claude Code appends every prompt to
/// `~/.claude/history.jsonl` with its `sessionId`; only the file's last line is read (the prompt text is never used).
/// Session → project: the Archie snapshot row with that session name, else the session's own declaration
/// (`sessions/<pid>.json` sessionId → pid → `run-status/tabs/<slug>.pid` → `<slug>.identity` line 3).
enum NotchBandPromptFocus {
    /// A prompt older than this no longer says where the user is.
    static let maxAge: TimeInterval = 6 * 3600

    /// Sessions that received a prompt since `since`, newest first (one entry per session, its latest prompt).
    static func recentPrompts(historyURL: URL, since: Date) -> [(session: String, at: Date)] {
        guard let h = try? FileHandle(forReadingFrom: historyURL) else { return [] }
        defer { try? h.close() }
        let end = (try? h.seekToEnd()) ?? 0
        let start = end > 262_144 ? end - 262_144 : 0
        try? h.seek(toOffset: start)
        guard let data = try? h.readToEnd(), let text = String(data: data, encoding: .utf8) else { return [] }
        var seen = Set<String>(); var out: [(String, Date)] = []
        for line in text.split(separator: "\n").reversed() {
            guard let obj = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let session = obj["sessionId"] as? String, !session.isEmpty else { continue }
            let at = Date(timeIntervalSince1970: ((obj["timestamp"] as? Double) ?? 0) / 1000)
            if at < since { break }
            if seen.insert(session).inserted { out.append((session, at)) }
        }
        return out
    }

    /// Live round 4 (the user 12-03: "this session disappeared from the band"): Archie's snapshot does not list every
    /// session (this env-settings session was missing), so every session the user prompted in the last `recentWindow`
    /// becomes a project row when its project is not on the snapshot. Returns the focus (last prompt's project) and the
    /// extra rows.
    static let recentWindow: TimeInterval = 30 * 60
    static func supplement(snapshot: NotchBandSnapshot, projects: [NotchBandProject], claudeDir: URL, now: Date,
                           transcriptDate: (String) -> Date?) -> (focus: String?, extras: [NotchBandProject]) {
        let history = claudeDir.appendingPathComponent("history.jsonl")
        let recent = recentPrompts(historyURL: history, since: now.addingTimeInterval(-max(recentWindow, 0)))
        var shown = Set(projects.map(\.slug)); var extras: [NotchBandProject] = []
        var focus: String?
        for (i, r) in recent.enumerated() {
            guard let slug = snapshot.agents.first(where: { $0.name == r.session })?.project
                    ?? declaredProject(session: r.session, claudeDir: claudeDir), !slug.isEmpty else { continue }
            if i == 0 || focus == nil { focus = focus ?? slug }
            guard !shown.contains(slug) else { continue }
            shown.insert(slug)
            let tasks = taskList(session: r.session, claudeDir: claudeDir)
            let busy = (transcriptDate(r.session).map { now.timeIntervalSince($0) < 90 } ?? false) || now.timeIntervalSince(r.at) < 90
            let finished = transcriptDate(r.session) ?? r.at
            extras.append(NotchBandProject(slug: slug, name: NotchBandMapping.displayName(slug),
                                           state: busy ? .working : NotchBandMapping.settled(.quiet, finishedAt: finished, now: now),
                                           task: tasks?.current ?? tasks?.lastDone, done: tasks?.done, total: tasks?.total,
                                           lastActive: r.at, sessions: [r.session],
                                           taskIsDone: tasks?.current == nil && tasks?.lastDone != nil, active: tasks?.current == nil ? 0 : 1))
        }
        // A last prompt older than the window still sets the focus (as before), without adding a row for it.
        if focus == nil, let r = resolve(snapshot: snapshot, projects: projects + extras, claudeDir: claudeDir, now: now, transcriptDate: transcriptDate) {
            focus = r.slug
            if let e = r.extra { extras.append(e) }
        }
        return (focus, extras)
    }

    static func lastPrompt(historyURL: URL) -> (session: String, at: Date)? {
        guard let h = try? FileHandle(forReadingFrom: historyURL) else { return nil }
        defer { try? h.close() }
        let end = (try? h.seekToEnd()) ?? 0
        let start = end > 65_536 ? end - 65_536 : 0
        try? h.seek(toOffset: start)
        guard let data = try? h.readToEnd(), let text = String(data: data, encoding: .utf8) else { return nil }
        for line in text.split(separator: "\n").reversed() {
            guard let obj = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let session = obj["sessionId"] as? String, !session.isEmpty else { continue }
            let ms = (obj["timestamp"] as? Double) ?? 0
            return (session, Date(timeIntervalSince1970: ms / 1000))
        }
        return nil
    }

    static func declaredProject(session: String, claudeDir: URL) -> String? {
        let fm = FileManager.default
        let sessions = claudeDir.appendingPathComponent("sessions")
        var pid: String?
        for f in (try? fm.contentsOfDirectory(at: sessions, includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "json" {
            guard let d = fm.contents(atPath: f.path), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  o["sessionId"] as? String == session else { continue }
            pid = (o["pid"] as? Int).map(String.init) ?? f.deletingPathExtension().lastPathComponent
            break
        }
        guard let pid else { return nil }
        let tabs = claudeDir.appendingPathComponent("run-status/tabs")
        for f in (try? fm.contentsOfDirectory(at: tabs, includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "pid" {
            guard let p = try? String(contentsOf: f, encoding: .utf8), p.trimmingCharacters(in: .whitespacesAndNewlines) == pid else { continue }
            let identity = f.deletingPathExtension().appendingPathExtension("identity")
            let lines = ((try? String(contentsOf: identity, encoding: .utf8)) ?? "").split(separator: "\n", omittingEmptySubsequences: false)
            if lines.count >= 3 {
                let project = lines[2].trimmingCharacters(in: .whitespaces)
                if !project.isEmpty, project != "_" { return project }
            }
        }
        return nil
    }

    /// The session's native task list (`tasks/<session>/*.json`): done / total and the task in progress.
    static func taskList(session: String, claudeDir: URL) -> (done: Int, total: Int, current: String?, lastDone: String?)? {
        let dir = claudeDir.appendingPathComponent("tasks/\(session)")
        let files = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "json" }
        var done = 0, total = 0; var current: String?
        var lastDone: (Date, String)?
        for f in files {
            guard let d = FileManager.default.contents(atPath: f.path), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { continue }
            let status = o["status"] as? String ?? ""
            if status == "deleted" { continue }
            total += 1
            if status == "completed" {
                done += 1
                let m = ((try? FileManager.default.attributesOfItem(atPath: f.path))?[.modificationDate] as? Date) ?? .distantPast
                let name = (o["subject"] as? String) ?? ""
                if !name.isEmpty, lastDone == nil || m > lastDone!.0 { lastDone = (m, name) }
            }
            if status == "in_progress", current == nil { current = (o["activeForm"] as? String) ?? (o["subject"] as? String) }
        }
        return total == 0 ? nil : (done, total, current, lastDone?.1)
    }

    /// Focus slug + (when that project is not on the snapshot) a project row built from the session itself.
    static func resolve(snapshot: NotchBandSnapshot, projects: [NotchBandProject], claudeDir: URL, now: Date,
                        transcriptDate: (String) -> Date?) -> (slug: String, extra: NotchBandProject?)? {
        guard let (session, at) = lastPrompt(historyURL: claudeDir.appendingPathComponent("history.jsonl")),
              now.timeIntervalSince(at) <= maxAge else { return nil }
        let slug = snapshot.agents.first(where: { $0.name == session })?.project ?? declaredProject(session: session, claudeDir: claudeDir)
        guard let slug, !slug.isEmpty else { return nil }
        if projects.contains(where: { $0.slug == slug }) { return (slug, nil) }
        let tasks = taskList(session: session, claudeDir: claudeDir)
        let busy = (transcriptDate(session).map { now.timeIntervalSince($0) < 90 } ?? false) || now.timeIntervalSince(at) < 90
        return (slug, NotchBandProject(slug: slug, name: NotchBandMapping.displayName(slug), state: busy ? .working : .quiet,
                                       task: tasks?.current ?? tasks?.lastDone, done: tasks?.done, total: tasks?.total, lastActive: at,
                                       sessions: [session], taskIsDone: tasks?.current == nil && tasks?.lastDone != nil, active: tasks?.current == nil ? 0 : 1))
    }
}

// MARK: - Run alerts (the user 12-03 review, item 6)

/// chain-guard keeps one `~/.claude/chains/<name>.json` per watched job (`state`: running | stalled | done | failed,
/// `updated` epoch seconds). A finished job shows a green pill for `doneWindow`; a stalled or failed one shows a red
/// pill for as long as it stays that way (until someone resumes or acks it).
struct NotchBandAlert: Equatable, Identifiable, Sendable {
    enum Kind: Sendable { case done, stalled, failed }
    var name: String; var kind: Kind; var at: Date
    var id: String { name }
    /// The pill's short name (the user 12-04: "Archie done" read as if the whole project finished → "Archie-lanes"): the
    /// project's name, a hyphen, then what is left of the job name once the project and bare numbers (versions such as
    /// 62825) are dropped. "archie-62825-lanes" → "Archie-lanes"; "antenna-v5" → "Antenna-v5"; "archie-62825" → "Archie-62825".
    func shortName(knownSlugs: [String]) -> String {
        let lower = name.lowercased()
        let slug = knownSlugs.filter({ lower == $0 || lower.hasPrefix($0 + "-") }).max(by: { $0.count < $1.count })
            ?? String(lower.split(separator: "-").first ?? Substring(lower))
        let rest = lower.count > slug.count ? String(lower.dropFirst(slug.count + 1)).split(separator: "-").map(String.init) : []
        let words = rest.filter { !$0.allSatisfy(\.isNumber) }
        let tail = (words.isEmpty ? rest : words).joined(separator: "-")
        let project = NotchBandMapping.displayName(slug)
        return tail.isEmpty ? project : project + "-" + tail
    }
    /// Short names, problems first then newest; two jobs that shorten to the same name show once.
    static func shortened(_ alerts: [NotchBandAlert], knownSlugs: [String]) -> [NotchBandAlert] {
        var seen = Set<String>()
        return alerts.compactMap { a in
            let n = a.shortName(knownSlugs: knownSlugs)
            return seen.insert(n).inserted ? NotchBandAlert(name: n, kind: a.kind, at: a.at) : nil
        }
    }
}

enum NotchBandAlerts {
    static let doneWindow: TimeInterval = 10 * 60
    static let maxShown = 2

    static func load(chainsDir: URL, now: Date) -> [NotchBandAlert] {
        let fm = FileManager.default
        var out: [NotchBandAlert] = []
        for f in (try? fm.contentsOfDirectory(at: chainsDir, includingPropertiesForKeys: nil)) ?? [] where f.pathExtension == "json" {
            guard let d = fm.contents(atPath: f.path), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let state = o["state"] as? String else { continue }
            let name = (o["name"] as? String) ?? f.deletingPathExtension().lastPathComponent
            let at = Date(timeIntervalSince1970: (o["done_at"] as? Double) ?? (o["updated"] as? Double) ?? 0)
            switch state {
            case "done" where now.timeIntervalSince(at) <= doneWindow: out.append(NotchBandAlert(name: name, kind: .done, at: at))
            case "stalled": out.append(NotchBandAlert(name: name, kind: .stalled, at: at))
            case "failed": out.append(NotchBandAlert(name: name, kind: .failed, at: at))
            default: break
            }
        }
        // Problems first, then newest.
        return out.sorted { l, r in
            let lp = l.kind != .done, rp = r.kind != .done
            if lp != rp { return lp }
            return l.at > r.at
        }.prefix(maxShown).map { $0 }
    }
}

// MARK: - Open review pages (the user 12-03: "cherryroad should not have cleared, I haven't responded to the review page")

/// Archie counts a page as "needs you" only while the docking session's record file exists; that record can be spent
/// while the page is still open and unanswered (seen 12-03). The band also asks the review pane directly: a page in
/// `~/.claude/.review-pane-stack` whose window process is alive and whose `comments.jsonl` has no Send (`done`) yet
/// makes the project it belongs to "needs you". Page → project: the page folder's name starts with the project slug
/// (letters and digits only, e.g. `cherryroad-review-1203` → `cherryroad`).
enum NotchBandOpenPages {
    static func waitingSlugs(stackURL: URL, slugs: [String], isAlive: (Int32) -> Bool) -> Set<String> {
        guard let text = try? String(contentsOf: stackURL, encoding: .utf8) else { return [] }
        func norm(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }
        var out = Set<String>()
        for line in text.split(separator: "\n") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard f.count >= 3, let pid = Int32(f[0]), isAlive(pid), f[2] != "-" else { continue }
            let dir = URL(fileURLWithPath: f[2])
            let comments = (try? String(contentsOf: dir.appendingPathComponent("comments.jsonl"), encoding: .utf8)) ?? ""
            if comments.contains("\"done\":true") { continue }                      // answered (Send pressed)
            let base = norm(dir.lastPathComponent)
            if let slug = slugs.filter({ !norm($0).isEmpty && base.hasPrefix(norm($0)) }).max(by: { norm($0).count < norm($1).count }) {
                out.insert(slug)
            }
        }
        return out
    }

    /// the user 12-03 22:3x ("cherry road needs me drop - that one should remain pink") + "I don't want it to be on a timer"
    /// (to the Archie session): same rule as Archie 62.8.24's peek. A dock record `run-status/review-docks/<session>.json`
    /// keeps its page's project "needs you" while (1) the page has no Send (`done`) since `docked_at`, (2) the user has typed
    /// nothing in that session since `docked_at` (history.jsonl), and (3) the owning session is still alive (its pid's
    /// `sessions/<pid>.json` still names that session). Window open or closed does not matter; there is no timer.
    /// Page → project: the project of the session that docked it (`projectOf`), else the page folder's name prefix.
    static func waitingFromDocks(claudeDir: URL, slugs: [String], isAlive: (Int32) -> Bool,
                                 projectOf: (String) -> String? = { _ in nil }) -> [String: Date] {
        func norm(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }
        let fm = FileManager.default
        let docks = claudeDir.appendingPathComponent("run-status/review-docks")
        guard let files = try? fm.contentsOfDirectory(at: docks, includingPropertiesForKeys: nil) else { return [:] }
        let iso = ISO8601DateFormatter()
        var lastTurn: [String: Date]? = nil
        var out: [String: Date] = [:]
        for f in files where f.pathExtension == "json" {
            guard let d = try? Data(contentsOf: f), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                  let sid = o["sessionId"] as? String, let pid = (o["pid"] as? NSNumber)?.int32Value,
                  let dir = o["page_dir"] as? String, let atS = o["docked_at"] as? String, let at = iso.date(from: atS) else { continue }
            // (3) owning session alive, and the pid still belongs to it (not a reused pid)
            guard isAlive(pid),
                  let sd = try? Data(contentsOf: claudeDir.appendingPathComponent("sessions/\(pid).json")),
                  let so = try? JSONSerialization.jsonObject(with: sd) as? [String: Any], (so["sessionId"] as? String) == sid else { continue }
            // (1) no Send since the dock
            let comments = (try? String(contentsOf: URL(fileURLWithPath: dir).appendingPathComponent("comments.jsonl"), encoding: .utf8)) ?? ""
            let answered = comments.split(separator: "\n").contains { line in
                guard line.contains("\"done\":true") else { return false }
                guard let lo = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                      let ts = lo["ts"] as? String, let t = iso.date(from: ts) ?? ISO8601DateFormatter.fractional.date(from: ts) else { return true }
                return t >= at
            }
            if answered { continue }
            // (2) no turn of his in that session since the dock
            if lastTurn == nil { lastTurn = lastTurns(historyURL: claudeDir.appendingPathComponent("history.jsonl")) }
            if let t = lastTurn?[sid], t > at { continue }
            let base = norm(URL(fileURLWithPath: dir).lastPathComponent)
            // the user 12-03 23:0x: Env Settings' page "notchband-r6-1203" did not start with its slug, so the band missed it.
            let owner = projectOf(sid).flatMap { p in slugs.first { norm($0) == norm(p) } ?? p }
            if let slug = owner ?? slugs.filter({ !norm($0).isEmpty && base.hasPrefix(norm($0)) }).max(by: { norm($0).count < norm($1).count }) {
                out[slug] = min(out[slug] ?? at, at)
            }
        }
        return out
    }
    /// Latest prompt time per session from the last 2 MB of history.jsonl.
    static func lastTurns(historyURL: URL) -> [String: Date] {
        guard let h = try? FileHandle(forReadingFrom: historyURL) else { return [:] }
        defer { try? h.close() }
        let end = (try? h.seekToEnd()) ?? 0
        try? h.seek(toOffset: end > 2_097_152 ? end - 2_097_152 : 0)
        guard let data = try? h.readToEnd(), let text = String(data: data, encoding: .utf8) else { return [:] }
        var out: [String: Date] = [:]
        for line in text.split(separator: "\n") {
            guard let o = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let sid = o["sessionId"] as? String, let ms = o["timestamp"] as? Double else { continue }
            let t = Date(timeIntervalSince1970: ms / 1000)
            if t > out[sid] ?? .distantPast { out[sid] = t }
        }
        return out
    }
}

extension ISO8601DateFormatter {
    static let fractional: ISO8601DateFormatter = { let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f }()
}

// MARK: - Next-call countdown (the user 12-03 ideas page, item 3)

/// A timed calendar event: the next one of the day shows all day (12-04) until `tail` after it starts. Every timed event counts
/// (the user 12-03 22:0x: "let's see if we can add all calendar events"); until then only video-link events did.
struct NotchBandCall: Equatable, Sendable {
    var title: String; var start: Date
    static let leadTime: TimeInterval = 15 * 60
    static let tail: TimeInterval = 10 * 60
    static let linkHosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com", "whereby.com",
                            "facetime.apple.com", "around.co", "gather.town", "slack.com/huddle", "chime.aws"]

    /// Which event the pill shows: the soonest one not yet started; else the one that started most recently.
    static func pick(_ calls: [NotchBandCall], now: Date) -> NotchBandCall? {
        let live = calls.filter { $0.label(now: now) != nil }
        if let next = live.filter({ $0.start > now }).min(by: { $0.start < $1.start }) { return next }
        return live.max(by: { $0.start < $1.start })
    }
    /// True when any of the event's text carries a known video-meeting link (kept; no longer a filter).
    static func hasVideoLink(url: URL?, location: String?, notes: String?) -> Bool {
        let text = [url?.absoluteString, location, notes].compactMap { $0?.lowercased() }.joined(separator: " ")
        return linkHosts.contains { text.contains($0) }
    }
    /// The pill's words. the user 12-04 ("just have notchband show whatever is next for the day"): the next event of the
    /// day shows all day, not only from 15 min before — "at 14:30" when it is an hour or more away, "8 min" inside the
    /// hour, "Now" from the start until `tail` after; nil once it is over or when it is not today.
    func label(now: Date, calendar: Calendar = .current) -> String? {
        let d = start.timeIntervalSince(now)
        if d < -Self.tail || !calendar.isDate(start, inSameDayAs: now) { return nil }
        if d >= 3600 { return Self.clock.string(from: start) }   // the user 12-07: just the time, no "at"
        if d > 0 { return "\(max(1, Int((d / 60).rounded(.up)))) min" }   // the user 12-04: no "In"
        return "Now"
    }
    static let clock: DateFormatter = { let f = DateFormatter(); f.timeStyle = .short; f.dateStyle = .none; return f }()
}

// MARK: - Layout (who goes where)

struct NotchBandLayout: Equatable {
    var focused: NotchBandProject?
    /// Every project that needs you, as pink chips from the far left, the one waiting longest first (the user 12-03 23:0x:
    /// "I would want it to go right after Cherry Road based on the order of the projects that need me"). The current
    /// project joins them when it needs you, instead of sitting last.
    var chips: [NotchBandProject]
    var chip: NotchBandProject? { chips.first }
    /// Every other project, most urgent first (left to right from the far-left edge).
    var left: [NotchBandProject]
    /// Projects dropped because they did not fit (shown as "+N").
    var overflow: Int
    /// Where the current project sits among `left` (the user 12-04: it follows the same order — with the idle ones when idle,
    /// at the end of the running ones when running — instead of always sitting last).
    var focusedAt: Int = 0

    /// `widthOf` measures one left item (dots + name); `chipWidth` the chip; `available` the left strip's width.
    static func make(projects: [NotchBandProject], focusSlug: String?, available: CGFloat = .infinity,
                     spacing: CGFloat = 10, widthOf: (NotchBandProject) -> CGFloat = { _ in 0 },
                     chipWidth: (NotchBandProject) -> CGFloat = { _ in 0 }, plusWidth: (Int) -> CGFloat = { _ in 0 },
                     focusedWidth: (NotchBandProject) -> CGFloat = { _ in 0 }, reserved: CGFloat = 0) -> NotchBandLayout {
        let ordered = projects.sorted(by: NotchBandMapping.urgencyOrder)
        let chips = ordered.filter { $0.state == .needsYou }.sorted { l, r in
            switch (l.waitingSince, r.waitingSince) {
            case let (a?, b?): return a != b ? a < b : l.slug < r.slug
            case (_?, nil): return true
            case (nil, _?): return false
            default: return NotchBandMapping.urgencyOrder(l, r)
            }
        }
        let others = ordered.filter { $0.state != .needsYou }
        let focused = others.first { $0.slug == focusSlug } ?? (chips.contains { $0.slug == focusSlug } ? nil : others.first)
        var left = others.filter { $0.slug != focused?.slug }
        var overflow = 0
        func total() -> CGFloat {
            // the user 12-03 live: the current project lives on the LEFT too (last, nearest the notch), so it counts here.
            var w = reserved + chips.reduce(0) { $0 + chipWidth($1) } + (focused.map(focusedWidth) ?? 0)
            var count = chips.count + (focused == nil ? 0 : 1)
            for p in left { w += widthOf(p); count += 1 }
            if overflow > 0 { w += plusWidth(overflow); count += 1 }
            return w + spacing * CGFloat(max(count - 1, 0))
        }
        // Drop the quietest, oldest first (the end of the urgency order).
        while !left.isEmpty, total() > available {
            left.removeLast()
            overflow += 1
        }
        // the user 12-04: "Idle sessions should move to the left. So the order becomes: blocked/needs me, idle, working."
        // Overflow above still drops the quietest first; only the display order changes.
        left = left.filter { $0.state != .working } + left.filter { $0.state == .working }
        let at = focused?.state == .working ? left.count : left.filter { $0.state != .working }.count
        return NotchBandLayout(focused: focused, chips: chips, left: left, overflow: overflow, focusedAt: at)
    }

    /// Nothing is working or waiting on the user anywhere (the focused project included): the left strip shows the
    /// Archie colour strip instead of a list of quiet names (the user 12-03: "if no projects are running, then we just
    /// bring that colorful strip").
    var idle: Bool {
        let all = [focused].compactMap { $0 } + chips + left
        return !all.contains { $0.state == .working || $0.state == .needsYou }
    }
}

// MARK: - CPU and memory load (the user 12-03 round 6: picked "C · Archie squares, no numbers")

/// CPU busy % and memory pressure % (100 − kern.memorystatus_level: what macOS itself uses for memory pressure; "memory
/// used" is near full all the time because of cache, so it is not shown).
struct NotchBandLoad: Equatable, Sendable {
    var cpu: Double; var mem: Double
    /// Squares lit out of ten.
    static func lit(_ pct: Double) -> Int { max(0, min(10, Int((pct / 10).rounded()))) }
}

/// Reads the Mac's load; CPU is the share of non-idle ticks since the previous call (the first call has no CPU yet).
final class NotchBandLoadSampler {
    private var prev: [UInt64]?
    func sample() -> NotchBandLoad? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard r == KERN_SUCCESS else { return nil }
        let t = [UInt64(info.cpu_ticks.0), UInt64(info.cpu_ticks.1), UInt64(info.cpu_ticks.2), UInt64(info.cpu_ticks.3)]   // user, system, idle, nice
        defer { prev = t }
        guard let p = prev else { return nil }
        let d = zip(t, p).map { $0 &- $1 }
        let total = d.reduce(0, +)
        guard total > 0 else { return nil }
        let cpu = 100 * Double(total - d[2]) / Double(total)
        var level: Int32 = 0; var size = MemoryLayout<Int32>.size
        let mem = sysctlbyname("kern.memorystatus_level", &level, &size, nil, 0) == 0 ? Double(100 - level) : 0
        return NotchBandLoad(cpu: cpu, mem: mem)
    }
}
