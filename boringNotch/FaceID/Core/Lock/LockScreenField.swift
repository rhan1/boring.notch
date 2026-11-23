// Part of the Face ID addition to Boring Notch (GPL-3.0).

import AppKit
import ApplicationServices

/// Reads, through Accessibility, whether the lock screen's password field is
/// on screen and focused. Keys that arrive before that are dropped by
/// loginwindow ("View is hidden password field length = 0").
enum LockScreenField {
    enum Probe: Equatable {
        /// The focused element is the secure password field.
        case ready
        /// Accessibility answered, but the password field is not focused yet.
        case notYet
        /// Accessibility gave no answer for the lock screen.
        case unknown
    }

    static func probe() -> Probe {
        guard let pid = NSRunningApplication
            .runningApplications(withBundleIdentifier: "com.apple.loginwindow")
            .first?.processIdentifier
        else { return .unknown }
        let app = AXUIElementCreateApplication(pid)
        // Called on the main queue: never wait long for loginwindow.
        AXUIElementSetMessagingTimeout(app, 0.2)
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &value)
        switch result {
        case .success:
            guard let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return .notYet }
            let element = value as! AXUIElement
            var subrole: CFTypeRef?
            AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole)
            return (subrole as? String) == (kAXSecureTextFieldSubrole as String) ? .ready : .notYet
        case .noValue:
            return .notYet
        default:
            return .unknown
        }
    }
}
