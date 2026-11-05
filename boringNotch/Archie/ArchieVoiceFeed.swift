import Combine
import Defaults
import Foundation

enum ArchieVoiceState: String, CaseIterable {
    case listening, thinking, speaking, dictating, off
    var label: String { rawValue.capitalized }
}

@MainActor
final class ArchieVoiceFeed: ObservableObject {
    static let shared = ArchieVoiceFeed()
    static let stateName = Notification.Name("com.archie.voice.state")
    static let ackName = Notification.Name("com.archie.notch.ack")
    @Published private(set) var state: ArchieVoiceState = .off
    @Published private(set) var level: Double = 0
    @Published private(set) var tone: Double = 0.5
    @Published private(set) var columnHeights: [Double] = []
    private var columnMeter = ArchieColumnMeter()
    private var lastColumnUpdate: Date?
    private(set) var received = 0
    private(set) var acknowledgements = 0
    private(set) var states: [ArchieVoiceState] = []
    private(set) var staleAfter: Double?
    private var lastMessage: Date?
    private var target: Double?
    private var lastStepAt: Double?
    private var lastMessageAt: Double?
    private var lastAck = Date.distantPast
    private var observer: NSObjectProtocol?
    private var timer: DispatchSourceTimer?
    private var preference: AnyCancellable?
    private let center: DistributedNotificationCenter

    init(center: DistributedNotificationCenter = .default()) {
        self.center = center
        preference = Defaults.publisher(.archieNotch).receive(on: RunLoop.main).sink { [weak self] change in
            self?.setEnabled(change.newValue)
        }
        setEnabled(Defaults[.archieNotch])
    }

    func stop() {
        preference?.cancel()
        preference = nil
        setEnabled(false)
    }

    private func setEnabled(_ enabled: Bool) {
        if !enabled {
            if let observer { center.removeObserver(observer) }
            observer = nil
            timer?.cancel()
            timer = nil
            // Preference off must not send an ack, including this transition.
            state = .off
            level = 0
            target = nil
            lastStepAt = nil
            lastMessageAt = nil
            resetColumns()
            return
        }
        guard observer == nil else { return }
        observer = center.addObserver(forName: Self.stateName, object: nil, queue: nil) { [weak self] notification in
            // DNC's main queue callback stays synchronous with the probe's RunLoop.
            MainActor.assumeIsolated { self?.receive(notification) }
        }
    }

    private func startHeartbeat() {
        guard timer == nil else { return }
        let heartbeat = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        heartbeat.schedule(deadline: .now() + 1.0 / 60, repeating: 1.0 / 60, leeway: .nanoseconds(0))
        heartbeat.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.tick() }
        }
        heartbeat.resume()
        timer = heartbeat
    }

    private func receive(_ notification: Notification) {
        guard Defaults[.archieNotch], let info = notification.userInfo,
              let raw = info["state"] as? String, let next = ArchieVoiceState(rawValue: raw),
              let incoming = info["level"] as? Double, incoming.isFinite,
              info["seq"] is Int, let timestamp = info["ts"] as? Double, timestamp.isFinite,
              abs(Date().timeIntervalSince1970 - timestamp) < 2 else { return }
        received += 1
        let now = Date()
        let receivedAt = now.timeIntervalSince1970
        (level, lastStepAt) = Self.catchUp(level: level, target: target, lastStepAt: lastStepAt,
            now: receivedAt, lastMessageAt: lastMessageAt, inclusive: false)
        level = Self.nextLevel(current: level, incoming: incoming, dt: 1.0 / 30)
        target = incoming
        lastStepAt = receivedAt
        lastMessageAt = receivedAt
        lastMessage = now
        if ArchiePolish.isOn {
            tone = ArchieColumnMeter.tone(from: info)
            if next == .dictating {
                if state != .dictating { resetColumns() }
                updateColumns()
            } else { resetColumns() }
        }
        if states.last != next { states.append(next) }
        if state != next {
            state = next
            if next == .off {
                level = 0
                target = nil
                lastStepAt = nil
                lastMessageAt = nil
            }
            ack()
        }
        if next == .off {
            timer?.cancel(); timer = nil
            target = nil
            lastStepAt = nil
            lastMessageAt = nil
        }
        else { startHeartbeat() }
    }

    private func tick() {
        guard Defaults[.archieNotch], state != .off else { return }
        if let lastMessage, Date().timeIntervalSince(lastMessage) >= 2 {
            staleAfter = Date().timeIntervalSince(lastMessage)
            NSLog("STALE off_after_s=%.1f", staleAfter ?? 0)
            timer?.cancel(); timer = nil
            state = .off
            level = 0
            target = nil
            lastStepAt = nil
            lastMessageAt = nil
            resetColumns()
            if states.last != .off { states.append(.off) }
            ack()
        } else {
            (level, lastStepAt) = Self.catchUp(level: level, target: target, lastStepAt: lastStepAt,
                now: Date().timeIntervalSince1970, lastMessageAt: lastMessageAt, inclusive: true)
            if ArchiePolish.isOn && state == .dictating { updateColumns() }
            if Date().timeIntervalSince(lastAck) >= 0.5 { ack() }
        }
    }

    private func resetColumns() {
        columnMeter = ArchieColumnMeter()
        columnHeights = []
        lastColumnUpdate = nil
    }

    private func updateColumns() {
        let now = Date()
        columnMeter.advance(level: level, tone: tone, dt: lastColumnUpdate.map { now.timeIntervalSince($0) } ?? 1.0 / 30)
        lastColumnUpdate = now
        columnHeights = columnMeter.heights
    }

    private func ack() {
        guard Defaults[.archieNotch] else { return }
        lastAck = Date()
        center.postNotificationName(Self.ackName, object: nil,
            userInfo: ["ts": lastAck.timeIntervalSince1970, "version": "2.8.4"], deliverImmediately: true)
        acknowledgements += 1
    }

    static func catchUp(level: Double, target: Double?, lastStepAt: Double?, now: Double, lastMessageAt: Double?, inclusive: Bool) -> (level: Double, lastStepAt: Double?) {
        guard let target, let lastStepAt, let lastMessageAt, now - lastMessageAt <= 0.1 else { return (level, lastStepAt) }
        let elapsed = now - lastStepAt
        // Heartbeats include coincident boundaries; a message owns its boundary.
        let steps = max(0, Int(inclusive
            ? floor((elapsed + 1e-9) * 30)
            : ceil((elapsed - 1e-9) * 30) - 1))
        var level = level
        let interval = 1.0 / 30
        for _ in 0..<steps {
            level = Self.nextLevel(current: level, incoming: target, dt: interval)
        }
        return (level, lastStepAt + Double(steps) * interval)
    }

    static func nextLevel(current: Double, incoming: Double, dt: Double) -> Double {
        let incoming = min(1, max(0, incoming))
        guard incoming < current else { return incoming }
        // A 40 ms release reaches within 5%% of the incoming value in 120 ms.
        let release = exp(-max(0, dt) / 0.040)
        return incoming + release * (current - incoming)
    }

    static func probe(arguments: [String]) -> Never {
        if arguments.contains("--archie-meter-probe") { meterProbe() }
        guard let index = arguments.firstIndex(of: "--archie-feed-probe"),
              arguments.count > index + 1, let duration = Double(arguments[index + 1]), duration > 0 else {
            fputs("Usage: boringNotch --archie-feed-probe <seconds> [--disabled]\n", stderr); exit(2)
        }
        // Volatile process-local override: the user's real preference is never written.
        UserDefaults.standard.setVolatileDomain(["archieNotch": !arguments.contains("--disabled")], forName: UserDefaults.argumentDomain)
        let feed = ArchieVoiceFeed()
        // Give an interpreted Swift poster a bounded startup allowance. The
        // requested observation interval begins at its first real message;
        // a disabled/no-sender probe still exits within its requested interval.
        let deadline = Date().addingTimeInterval(duration)
        if Defaults[.archieNotch] {
            let startupDeadline = Date().addingTimeInterval(min(6, duration))
            while feed.received == 0 && Date() < startupDeadline {
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            }
        }
        RunLoop.main.run(until: feed.received > 0 ? Date().addingTimeInterval(duration) : deadline)
        print("FEED rx=\(feed.received) ack_tx=\(feed.acknowledgements) states=\(feed.states.map(\.rawValue).joined(separator: ","))")
        if let stale = feed.staleAfter { print(String(format: "STALE off_after_s=%.1f", stale)) }
        feed.stop()
        exit(0)
    }

    private static func meterProbe() -> Never {
        let sequence = [0.2, 0.2, 0.9, 0.2, 0.2]
        let values = sequence.reduce(into: (current: 0.0, peak: 0.0)) { result, incoming in
            result.current = nextLevel(current: result.current, incoming: incoming, dt: 1.0 / 30)
            result.peak = max(result.peak, result.current)
        }
        print(String(format: "wing_peak=%.2f", values.peak))
        exit(0)
    }
}

/// The same predicate is used by layout and the offline precedence controls.
enum ArchieClosedPrecedence {
    static func shows(enabled: Bool, state: ArchieVoiceState, closed: Bool, hidden: Bool, battery: Bool, hud: Bool) -> Bool {
        enabled && state != .off && closed && !hidden && !battery && !hud
    }
    static func probe() -> Never {
        func active(battery: Bool = false, hud: Bool = false, closed: Bool = true, hidden: Bool = false) -> Bool {
            shows(enabled: true, state: .listening, closed: closed, hidden: hidden, battery: battery, hud: hud)
        }
        precondition(active()) // Replaces either music or face; neither is an input.
        precondition(!active(battery: true) && !active(hud: true) && !active(closed: false) && !active(hidden: true))
        precondition(!shows(enabled: false, state: .listening, closed: true, hidden: false, battery: false, hud: false))
        precondition(!shows(enabled: true, state: .off, closed: true, hidden: false, battery: false, hud: false))
        print("PRECEDENCE archie_over_music=1 archie_over_face=1 hud_over_archie=1")
        print("PRECEDENCE CONTROL open=hidden=disabled=off=battery=hud=suppressed")
        exit(0)
    }
}
