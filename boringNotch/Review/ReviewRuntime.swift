import AppKit
import Foundation
import Defaults

/// Process-local fixture mode, dispatched before the live app is constructed.
enum ReviewRuntime {
    static let active = CommandLine.arguments.contains("--render-review")
        && !CommandLine.arguments.contains("--legacy-review")
    @MainActor static var eventKitRequests = 0

    @MainActor static func configure() throws {
        // Volatile arguments override personal preferences without persisting them.
        let accent = try NSKeyedArchiver.archivedData(withRootObject:
            NSColor(srgbRed: 0.73, green: 0.65, blue: 1, alpha: 1), requiringSecureCoding: true)
        let slots: [MusicControlButton] = [.shuffle, .previous, .playPause, .next, .repeatMode]
        // Codable enum elements are JSON strings in Defaults' ArrayBridge.
        let serializedSlots = slots.map { MusicControlButton.bridge.serialize($0)! }
        UserDefaults.standard.setVolatileDomain([
            "firstLaunch": false, "showCalendar": true, "showIndices": true,
            "showMirror": false, "enableHaptics": false, "lightingEffect": false,
            "playerColorTinting": false, "sliderColor": "White",
            "autoScrollToNextEvent": false, "showFullEventTitles": false,
            "hideAllDayEvents": false, "useCustomAccentColor": true,
            "customAccentColorData": accent, "musicControlSlotLimit": 5,
            "musicControlSlots": CommandLine.arguments.contains("--review-bad-slots") ? slots.map(\.rawValue) : serializedSlots
        ], forName: UserDefaults.argumentDomain)
        guard Defaults[.musicControlSlots] == slots else {
            throw ReviewError.invalid("Review toolbar must contain five real controls")
        }
        print("B4 MUSIC controls=5")
        CalendarManager.reviewEvents = ReviewFixtures.events
    }
}

/// Every accidental URLSession request fails locally and is counted. The fixture
/// manager also receives an explicit session, independent of global registration.
final class ReviewNetwork: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private static var count = 0
    static var requests: Int { lock.withLock { count } }
    static func reset() { lock.withLock { count = 0 } }
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ReviewNetwork.self]
        return URLSession(configuration: configuration)
    }()

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.lock.withLock { Self.count += 1 }
        client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
    }
    override func stopLoading() {}

    @MainActor static func proveTrap() throws {
        _ = URLProtocol.registerClass(ReviewNetwork.self)
        // Known-bad input must hit the trap; it can never leave this process.
        let task = session.dataTask(with: URL(string: "https://offline.invalid/control")!)
        task.resume()
        let deadline = Date().addingTimeInterval(2)
        while task.state != .completed && Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
        guard task.state == .completed, requests == 1 else {
            throw ReviewError.invalid("Network counter positive control failed")
        }
        print("B4 NETWORK CONTROL blocked_request=counted requests=1")
        reset()
    }
}
