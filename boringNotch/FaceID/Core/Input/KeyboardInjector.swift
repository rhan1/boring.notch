// From FaceMac by c1osed1 — https://github.com/c1osed1/FaceMac (GPL-3.0).
// Adapted for Boring Notch.

import ApplicationServices
import Carbon.HIToolbox
import Foundation

/// Synthesises keystrokes via CGEvent. Requires Accessibility permission.
public final class KeyboardInjector {
    public enum InjectError: Error {
        case accessibilityNotTrusted
        case eventCreationFailed
    }

    public init() {}

    public static var isAccessibilityTrusted: Bool {
        AXIsProcessTrusted()
    }

    @discardableResult
    public static func requestAccessibility(prompt: Bool = true) -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// Every synthetic key carries explicit, empty modifier flags. A key made
    /// from the HID event source otherwise inherits whatever modifier that
    /// source last saw, and a posted key whose key-up still carries Command
    /// leaves Command latched there: the password then arrives as Command
    /// shortcuts (one of them starts the lock screen's screenshot tool).
    public func type(_ text: String, interval: TimeInterval = 0) throws {
        guard Self.isAccessibilityTrusted else {
            throw InjectError.accessibilityNotTrusted
        }

        let source = CGEventSource(stateID: .hidSystemState)
        for scalar in text.unicodeScalars {
            var utf16 = Array(String(scalar).utf16)
            guard
                let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
                let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
            else {
                throw InjectError.eventCreationFailed
            }
            keyDown.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: &utf16)
            keyUp.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: &utf16)
            keyDown.flags = []
            keyUp.flags = []
            keyDown.post(tap: .cghidEventTap)
            keyUp.post(tap: .cghidEventTap)
            if interval > 0 { usleep(useconds_t(interval * 1_000_000)) }
        }
    }

    /// Select-all + delete, so typed text replaces anything already there.
    /// Only the key-down carries Command; the key-up is sent without it so
    /// nothing stays latched for the keys that follow.
    public func clearFocusedField() throws {
        guard Self.isAccessibilityTrusted else {
            throw InjectError.accessibilityNotTrusted
        }
        let source = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_A), keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_A), keyDown: false)
        down?.flags = .maskCommand
        up?.flags = []
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
        try press(virtualKey: CGKeyCode(kVK_Delete))
    }

    public func pressReturn() throws {
        try press(virtualKey: CGKeyCode(kVK_Return))
    }

    /// Presses a plain (non-modifier) key with no modifiers.
    public func press(virtualKey: CGKeyCode) throws {
        guard Self.isAccessibilityTrusted else {
            throw InjectError.accessibilityNotTrusted
        }
        let source = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: false)
        down?.flags = []
        up?.flags = []
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }

    /// True while the HID event source reports Command as held.
    public static var isCommandLatched: Bool {
        CGEventSource.flagsState(.hidSystemState).contains(.maskCommand)
    }

    /// Safety net after typing: if Command is still reported as held, send its
    /// key-up. Returns whether a release was needed.
    @discardableResult
    public func releaseCommandIfLatched() -> Bool {
        guard Self.isCommandLatched else { return false }
        let source = CGEventSource(stateID: .hidSystemState)
        let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_Command), keyDown: false)
        up?.flags = []
        up?.post(tap: .cghidEventTap)
        return true
    }
}
