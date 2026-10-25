#!/usr/bin/swift
import Foundation

// Foundation-only poster; no app, windows, microphone or audio.
// --stop-after is the stale-feed control (exits without posting off).
Thread.current.qualityOfService = .userInteractive
let activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "Bounded offline Archie voice IPC probe")
let args = CommandLine.arguments
let stopAfter: Double? = args.firstIndex(of: "--stop-after").flatMap { i in
    i + 1 < args.count ? Double(args[i + 1]) : nil
}
let center = DistributedNotificationCenter.default()
let began = Date()
var sequence = 0
while true {
    let t = Date().timeIntervalSince(began)
    if let stopAfter, t >= stopAfter { break }
    let state = t < 3 ? "listening" : t < 4 ? "thinking" : t < 6 ? "speaking" : t < 7 ? "dictating" : "off"
    let level = state == "off" ? 0 : 0.5 + 0.4 * sin(t * .pi * 2)
    center.postNotificationName(Notification.Name("com.archie.voice.state"), object: nil,
        userInfo: ["state": state, "level": level, "seq": sequence, "ts": Date().timeIntervalSince1970], deliverImmediately: true)
    sequence += 1
    if state == "off" { break }
    Thread.sleep(forTimeInterval: 1.0 / 30)
}

print("POST tx=\(sequence)")
ProcessInfo.processInfo.endActivity(activity)
