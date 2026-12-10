// notch-nostocks (the user 12-11): the open notch shows no market cards and starts no indices timer,
// while the Notch Band keeps its "band" acquirer on IndicesManager. The test bundle is unhosted (the
// app module is not linked), so these read the app's sources. RED on notchband 0b9576d (NotchHomeView
// builds IndicesCardsView and calls startTimer), GREEN after.
import XCTest

final class OpenNotchNoStocksTests: XCTestCase {
    private static let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().appendingPathComponent("boringNotch")

    private func source(_ path: String) throws -> String {
        try String(contentsOf: Self.app.appendingPathComponent(path), encoding: .utf8)
    }

    /// Swift sources of the open notch and the rest of the app (the band, its fixtures, the review
    /// renderers and the indices files themselves are the only places allowed to name the indices).
    private func openNotchSources() throws -> [(String, String)] {
        let allowed = ["Review/", "NotchBand/", "NotchBandCore/", "components/Indices/", "managers/IndicesManager.swift"]
        let walker = FileManager.default.enumerator(at: Self.app, includingPropertiesForKeys: nil)!
        var files: [(String, String)] = []
        for case let url as URL in walker where url.pathExtension == "swift" {
            let rel = String(url.path.dropFirst(Self.app.path.count + 1))
            guard !allowed.contains(where: { rel.hasPrefix($0) }) else { continue }
            files.append((rel, try String(contentsOf: url, encoding: .utf8)))
        }
        return files
    }

    func testOpenNotchHomeHasNoIndicesView() throws {
        let home = try source("components/Notch/NotchHomeView.swift")
        XCTAssertFalse(home.contains("IndicesCardsView"), "NotchHomeView still builds the market cards")
        XCTAssertFalse(home.contains("IndicesManager"), "NotchHomeView still holds IndicesManager")
        XCTAssertFalse(home.contains("startTimer"), "NotchHomeView still starts the indices timer")
        XCTAssertTrue(home.contains("MusicPlayerView(albumArtNamespace"), "the wide player must stay")
        XCTAssertTrue(home.contains("CalendarView()"), "the calendar must stay")
    }

    func testNothingInTheOpenNotchStartsTheIndices() throws {
        let files = try openNotchSources()
        XCTAssertGreaterThan(files.count, 50, "positive control: the sweep must see the app sources")
        let offenders = files.filter { $0.1.contains("IndicesCardsView") || $0.1.contains("IndicesManager") }.map(\.0)
        XCTAssertEqual(offenders, [], "outside the band, nothing may show or start the indices")
        XCTAssertFalse(try source("components/Settings/SettingsView.swift").contains("key: .showIndices"),
                       "the meaningless Show market indices toggle is gone")
        XCTAssertTrue(try source("models/Constants.swift").contains("Key<Bool>(\"showIndices\""),
                      "the Defaults key stays so old prefs still load")
    }

    func testIndicesManagerStillServesTheBand() throws {
        let manager = try source("managers/IndicesManager.swift")
        XCTAssertTrue(manager.contains("static let shared"))
        XCTAssertTrue(manager.contains("func acquire(_ client: String)"))
        XCTAssertTrue(manager.contains("func release(_ client: String)"))
        let band = try source("NotchBand/NotchBandController.swift")
        XCTAssertTrue(band.contains("IndicesManager.shared.acquire(\"band\")"), "the band acquires as \"band\"")
        XCTAssertTrue(band.contains("IndicesManager.shared.release(\"band\")"), "the band releases \"band\"")
        XCTAssertTrue(band.contains("IndicesManager.shared.$quotes"), "the band reads the quotes")
    }
}
