// NotchBandFixtures.swift — the band fixture the renderer and the tests share (the approved round-4 option-2 data:
// USAID needs you, Antenna focused + working, Archie quiet, CherryRoad done, ME Grants quiet, Env Settings working)
// and the markets from the approved render (Yahoo range=1d interval=5m, the query IndicesManager uses).
import Foundation

enum NotchBandFixtures {
    /// The fixture's clock: every timestamp below is relative to this instant.
    static let now = NotchBandMapping.parseDate("2026-12-03T10:00:00Z")!

    static let render = """
    {"generatedAt":"2026-12-03T09:59:58Z","agents":[
     {"name":"s-usaid","project":"usaid","status":"waiting","waitingSource":"question","kind":"session","role":"conversation","shortTask":"v9 pages","task":"v9 pages","taskSegments":["completed","completed","completed","inProgress","pending","pending"],"updated":"2026-12-03T09:59:58Z"},
     {"name":"s-usaid-2","project":"usaid","status":"working","kind":"dispatch","role":"executor","shortTask":"usaid-v9","updated":"2026-12-03T09:59:58Z"},
     {"name":"s-antenna","project":"antenna","status":"working","kind":"session","role":"conversation","shortTask":"v1 build","task":"v1 build","taskSegments":["completed","inProgress"],"updated":"2026-12-03T09:59:58Z"},
     {"name":"s-archie","project":"archie","status":"idle","kind":"session","role":"conversation","shortTask":"62.8.22 fixes","taskSegments":["completed","completed","completed","completed","pending","pending","pending"],"idleSince":"2026-12-03T09:50:00Z","updated":"2026-12-03T09:59:58Z"},
     {"name":"s-cherry","project":"cherryroad","status":"done","kind":"session","role":"conversation","shortTask":"refresh","taskSegments":["completed","pending","pending"],"updated":"2026-12-03T09:40:00Z"},
     {"name":"s-cherry-2","project":"cherryroad","status":"done","kind":"dispatch","role":"executor","shortTask":"cherryroad-v3","updated":"2026-12-03T09:40:00Z"},
     {"name":"s-me","project":"me-grants","status":"idle","kind":"session","role":"conversation","shortTask":"matching","taskSegments":["completed","completed","pending","pending"],"idleSince":"2026-12-03T09:45:00Z","updated":"2026-12-03T09:59:58Z"},
     {"name":"s-env","project":"env-settings","status":"working","kind":"session","role":"conversation","shortTask":"notch","taskSegments":["inProgress"],"updated":"2026-12-03T09:59:58Z"},
     {"name":"s-old","project":"gfn-wifi-danang","status":"idle","kind":"session","role":"conversation","shortTask":"old","idleSince":"2026-12-03T08:00:00Z","updated":"2026-12-03T09:59:58Z"}
    ]}
    """

    /// The render's transcript mtimes: Antenna is the session the user last typed into.
    static let transcriptDates: [String: Date] = [
        "s-antenna": now.addingTimeInterval(-20), "s-usaid": now.addingTimeInterval(-300),
        "s-env": now.addingTimeInterval(-120), "s-archie": now.addingTimeInterval(-600),
    ]

    struct Market { var short: String; var change: Double; var series: [Double] }
    static let markets: [Market] = [
        Market(short: "S&P", change: 0.20, series: [7395.71, 7385.56, 7399.25, 7418.34, 7421.02, 7413.11, 7416.33, 7409.44, 7405.03, 7396.38, 7386.64, 7386.18, 7389.48, 7387.27, 7393.40, 7398.15, 7394.99, 7401.66, 7405.05, 7408.55, 7412.27, 7406.78, 7395.52, 7402.27, 7405.03, 7400.06, 7400.45, 7404.28, 7407.94, 7405.76, 7400.93, 7405.80, 7401.88, 7403.21, 7406.08, 7411.04, 7414.22, 7419.29, 7418.87, 7419.25]),
        Market(short: "NDQ", change: -0.28, series: [24661.15, 24596.60, 24625.16, 24726.50, 24739.85, 24677.98, 24689.80, 24671.26, 24671.99, 24622.01, 24566.65, 24559.76, 24601.93, 24574.00, 24582.78, 24617.60, 24608.33, 24646.48, 24646.07, 24658.19, 24685.15, 24659.17, 24591.58, 24612.81, 24627.36, 24614.78, 24636.70, 24654.12, 24668.69, 24660.15, 24637.32, 24663.42, 24648.20, 24654.14, 24672.78, 24694.30, 24715.15, 24733.62, 24731.35, 24731.19]),
        Market(short: "DOW", change: 0.82, series: [51139.01, 51120.40, 51235.42, 51338.81, 51387.16, 51379.63, 51404.04, 51356.42, 51322.83, 51272.49, 51264.08, 51228.79, 51187.67, 51199.94, 51250.40, 51256.25, 51235.60, 51268.69, 51325.06, 51348.22, 51369.21, 51330.15, 51287.94, 51351.35, 51343.96, 51308.43, 51281.82, 51294.64, 51321.42, 51329.13, 51302.39, 51313.50, 51282.64, 51290.62, 51284.02, 51303.67, 51318.57, 51349.42, 51346.17, 51355.36]),
    ]
}
