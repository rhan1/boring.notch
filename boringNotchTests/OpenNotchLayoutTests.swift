// notch-nostocks: the open notch is as wide as its columns need, never below the original 640.
import XCTest

final class OpenNotchLayoutTests: XCTestCase {
    func testWidthFollowsTheColumns() {
        // the user's prefs: calendar on, mirror on, corner scaling default (on) → inset 19 + 12.
        XCTAssertEqual(OpenNotchLayout.width(camera: false, calendar: true, cornerRadiusScaling: true), 654)  // 300+12+280+62
        XCTAssertEqual(OpenNotchLayout.width(camera: true, calendar: true, cornerRadiusScaling: true), 934)   // +268+12
        XCTAssertEqual(OpenNotchLayout.width(camera: false, calendar: true, cornerRadiusScaling: false), 664)
        XCTAssertEqual(OpenNotchLayout.width(camera: true, calendar: true, cornerRadiusScaling: false), 944)
        XCTAssertLessThan(OpenNotchLayout.width(camera: false, calendar: true, cornerRadiusScaling: true), 924)
    }

    func testNeverBelowTheOriginal640() {
        XCTAssertEqual(OpenNotchLayout.width(camera: false, calendar: false, cornerRadiusScaling: true), 640)
        XCTAssertEqual(OpenNotchLayout.width(camera: true, calendar: false, cornerRadiusScaling: true), 642)
    }

    func testWindowHoldsTheWidestLayout() {
        for camera in [false, true] { for calendar in [false, true] { for scaling in [false, true] {
            XCTAssertLessThanOrEqual(OpenNotchLayout.width(camera: camera, calendar: calendar, cornerRadiusScaling: scaling),
                                     OpenNotchLayout.maximumWidth)
        } } }
        XCTAssertEqual(OpenNotchLayout.maximumWidth, 944)
        XCTAssertEqual(OpenNotchLayout.height, 176)
    }
}
