#!/usr/bin/swift
import Foundation

// Foundation-only 30Hz poster. A strict dispatch timer avoids the 200ms
// Thread.sleep coalescing imposed on a background/headless process.
let args = CommandLine.arguments
let stopAfter: Double? = args.firstIndex(of: "--stop-after").flatMap { i in
    i + 1 < args.count ? Double(args[i + 1]) : nil
}
let center = DistributedNotificationCenter.default()
let began = Date()
var sequence = 0
let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
timer.schedule(deadline: .now(), repeating: .nanoseconds(33_333_333), leeway: .nanoseconds(0))
timer.setEventHandler {
    if sequence == 0 { FileHandle.standardError.write(Data("POST START\n".utf8)) }
    let t = Date().timeIntervalSince(began)
    if let stopAfter, t >= stopAfter { print("POST tx=\(sequence)"); exit(0) }
    let state = t < 3 ? "listening" : t < 4 ? "thinking" : t < 6 ? "speaking" : t < 7 ? "dictating" : "off"
    let level = state == "off" ? 0 : 0.5 + 0.4 * sin(t * .pi * 2)
    center.postNotificationName(Notification.Name("com.archie.voice.state"), object: nil,
        userInfo: ["state": state, "level": level, "seq": sequence, "ts": Date().timeIntervalSince1970], deliverImmediately: true)
    sequence += 1
    if state == "off" { print("POST tx=\(sequence)"); exit(0) }
}
timer.resume()
dispatchMain()
