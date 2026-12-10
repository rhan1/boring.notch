// Open-notch width (notch-nostocks, the user 12-11: "Remove the stocks and narrow the open notch closer
// to its original size; keep the wide player and calendar"). Pure geometry, compiled into the app
// and the unhosted test bundle.
import CoreGraphics

/// The open notch's width follows its fixed columns: player 300 | camera 268 while the mirror is
/// open | calendar 280, 12 pt apart, plus ContentView's side insets (corner inset + 12 each side),
/// never narrower than the original 640.
enum OpenNotchLayout {
    static let player: CGFloat = 300    // MusicPlayerView
    static let camera: CGFloat = 268    // CameraPreviewView frame in NotchHomeView
    static let calendar: CGFloat = 280  // CalendarView frame in NotchHomeView
    static let spacing: CGFloat = 12    // NotchHomeView HStack spacing
    static let edgePadding: CGFloat = 12 // ContentView .padding([.horizontal, .bottom], 12) when open
    static let minimumWidth: CGFloat = 640 // the original Boring Notch open width
    static let height: CGFloat = 176
    /// Open NotchShape corner radii; ContentView pads by `top` with corner scaling on, else `bottom`.
    static let openedCorner: (top: CGFloat, bottom: CGFloat) = (top: 19, bottom: 24)

    static func sideInset(cornerRadiusScaling: Bool) -> CGFloat {
        (cornerRadiusScaling ? openedCorner.top : openedCorner.bottom) + edgePadding
    }

    static func width(camera: Bool, calendar: Bool, cornerRadiusScaling: Bool) -> CGFloat {
        let columns = [player] + (camera ? [Self.camera] : []) + (calendar ? [Self.calendar] : [])
        let content = columns.reduce(0, +) + spacing * CGFloat(columns.count - 1)
        return max(minimumWidth, content + 2 * sideInset(cornerRadiusScaling: cornerRadiusScaling))
    }

    static func size(camera: Bool, calendar: Bool, cornerRadiusScaling: Bool) -> CGSize {
        CGSize(width: width(camera: camera, calendar: calendar, cornerRadiusScaling: cornerRadiusScaling), height: height)
    }

    /// The widest the open notch gets (every column, larger inset); the window is this wide.
    static let maximumWidth = width(camera: true, calendar: true, cornerRadiusScaling: false)
}
