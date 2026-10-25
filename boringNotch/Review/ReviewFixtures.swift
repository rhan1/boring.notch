import AppKit
import SwiftUI

/// All review inputs are local, preflighted before any output is written.
struct ReviewFixtures {
    let album: NSImage
    let wallpaper: NSImage
    let listening: [NSImage]
    let speaking: [NSImage]
    let thinking: [NSImage]
    let apps: [NSImage]
    static let title = "Evening Light"
    static let artist = "Review Sessions · Sonoma"
    static let indices: [(String, String, String, Bool)] = [
        ("S&P 500", "5,815.20", "▲ 0.42 %", true),
        ("NASDAQ", "18,518.61", "▼ 0.31 %", false),
        ("DOW", "42,114.40", "▲ 0.15 %", true)
    ]

    static let events: [EventModel] = {
        let calendar = CalendarModel(id: "review", account: "Local fixture", title: "Today",
            color: NSColor(srgbRed: 0.73, green: 0.65, blue: 1, alpha: 1), isSubscribed: false, isReminder: false)
        let day = Calendar.current.startOfDay(for: Date())
        return [(10, 0, "Design review"), (13, 30, "Archie hardware session"), (16, 0, "Call with Sergey")]
            .enumerated().map { index, item in
                let start = Calendar.current.date(bySettingHour: item.0, minute: item.1, second: 0, of: day)!
                return EventModel(id: "review-\(index)", start: start, end: start.addingTimeInterval(1800),
                    title: item.2, location: nil, notes: nil, url: nil, isAllDay: false,
                    type: .event(.accepted), calendar: calendar, participants: [], timeZone: TimeZone.current,
                    hasRecurrenceRules: false, priority: nil)
            }
    }()

    // Forty deterministic values: up, down, and flat with a middle dip.
    static let series: [[Double]] = (0..<3).map { index in
        (0..<40).map { point in
            let t = Double(point) / 39
            let ripple = sin(t * .pi * 7) * 0.035 + sin(t * .pi * 19) * 0.014
            if index == 0 { return 0.28 + t * 0.40 + ripple }
            if index == 1 { return 0.72 - t * 0.36 + ripple }
            return 0.56 - 0.25 * exp(-pow((t - 0.52) / 0.17, 2)) + 0.035 * t + ripple * 0.45
        }
    }

    func frames(_ state: ReviewVoiceState) -> [NSImage] {
        switch state { case .listening: listening; case .speaking: speaking; case .thinking: thinking }
    }

    // Mean visible luminance across the same source canvas, with alpha over black.
    static func meanLuminance(_ image: NSImage) throws -> Double {
        guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else {
            throw ReviewError.invalid("Cannot read frame luminance")
        }
        var sum = 0.0
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                guard let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                sum += (0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent) * c.alphaComponent
            }
        }
        return sum / Double(bitmap.pixelsWide * bitmap.pixelsHigh)
    }

    init() throws {
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("ReviewFixtures") else {
            throw ReviewError.invalid("Missing ReviewFixtures resource directory")
        }
        func load(_ relative: String) throws -> NSImage {
            let url = root.appendingPathComponent(relative)
            guard let image = NSImage(contentsOf: url), image.isValid else {
                throw ReviewError.invalid("Missing or invalid fixture: \(relative)")
            }
            return image
        }
        album = try load("album-art.png")
        wallpaper = try load("wallpaper.png")
        listening = try (0..<8).map { try load(String(format: "listening/f%02d.png", $0)) }
        speaking = try (0..<8).map { try load(String(format: "speaking/f%02d.png", $0)) }
        thinking = try (0..<8).map { try load(String(format: "thinking/f%02d.png", $0)) }
        apps = try ["Music", "Calendar", "Notes", "Calculator"].map { name in
            let app = URL(fileURLWithPath: "/System/Applications/\(name).app")
            if let bundle = Bundle(url: app),
               let icon = bundle.object(forInfoDictionaryKey: "CFBundleIconFile") as? String {
                let filename = (icon as NSString).pathExtension.isEmpty ? icon + ".icns" : icon
                if let url = bundle.resourceURL?.appendingPathComponent(filename),
                   let image = NSImage(contentsOf: url), image.isValid { return image }
            }
            return try load("app-\(name.lowercased()).png")
        }
    }
}

enum ReviewError: Error, CustomStringConvertible {
    case invalid(String)
    var description: String { switch self { case .invalid(let message): message } }
}

extension Color {
    static func reviewHex(_ hex: UInt32) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 255) / 255,
              green: Double((hex >> 8) & 255) / 255,
              blue: Double(hex & 255) / 255, opacity: 1)
    }
}
