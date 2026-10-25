import AppKit
import SwiftUI

/// All review inputs are local, preflighted before any output is written.
struct ReviewFixtures {
    let album: NSImage
    let wallpaper: NSImage
    let listening: [NSImage]
    let speaking: [NSImage]
    let apps: [NSImage]
    static let title = "Evening Light"
    static let artist = "Review Sessions · Sonoma"
    static let indices: [(String, String, String, Bool)] = [
        ("S&P 500", "5,815.20", "▲ 0.42 %", true),
        ("NASDAQ", "18,518.61", "▼ 0.31 %", false),
        ("DOW", "42,114.40", "▲ 0.15 %", true)
    ]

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
