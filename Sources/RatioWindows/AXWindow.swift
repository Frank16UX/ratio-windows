import AppKit
import ApplicationServices

/// A thin wrapper around another app's window, reached through the Accessibility API.
/// Frames are in Accessibility coordinates (top-left of the main display is 0,0; y grows down).
struct AXWindow {
    let element: AXUIElement
    let pid: pid_t

    var appName: String {
        NSRunningApplication(processIdentifier: pid)?.localizedName ?? "App"
    }

    var title: String? {
        AX.copy(element, kAXTitleAttribute) as? String
    }

    var frame: CGRect? {
        guard let p = position, let s = size else { return nil }
        return CGRect(origin: p, size: s)
    }

    var position: CGPoint? {
        guard let value = AX.copy(element, kAXPositionAttribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    var size: CGSize? {
        guard let value = AX.copy(element, kAXSizeAttribute),
              CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value as! AXValue, .cgSize, &size) ? size : nil
    }

    /// Moves and resizes the window. Some apps clamp sizes (minimum widths, character grids),
    /// so read `frame` afterwards to see what actually happened.
    func setFrame(_ frame: CGRect) {
        // Apps that turn on "enhanced user interface" (often because a screen reader or
        // another tool asked) animate and sometimes ignore frame changes. Rectangle works
        // around this the same way: switch it off for the change, then restore it.
        let app = AXUIElementCreateApplication(pid)
        let enhanced = (AX.copy(app, "AXEnhancedUserInterface") as? Bool) == true
        if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) }
        defer { if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) } }

        // Size, then position, then size again: a window that grows before it moves
        // can be squeezed by the screen edge, and the second size call fixes that.
        setSize(frame.size)
        setPosition(frame.origin)
        setSize(frame.size)
    }

    private func setPosition(_ point: CGPoint) {
        var p = point
        if let value = AXValueCreate(.cgPoint, &p) {
            AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
        }
    }

    private func setSize(_ size: CGSize) {
        var s = size
        if let value = AXValueCreate(.cgSize, &s) {
            AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value)
        }
    }

    /// The focused window of the frontmost app (ignoring this app itself).
    static func frontmost() -> AXWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        let pid = app.processIdentifier
        let appElement = AXUIElementCreateApplication(pid)
        for attribute in [kAXFocusedWindowAttribute, kAXMainWindowAttribute] {
            if let value = AX.copy(appElement, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() {
                return AXWindow(element: value as! AXUIElement, pid: pid)
            }
        }
        if let windows = AX.copy(appElement, kAXWindowsAttribute) as? [AXUIElement], let first = windows.first {
            return AXWindow(element: first, pid: pid)
        }
        return nil
    }
}

enum AX {
    static func copy(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        return result == .success ? value : nil
    }

    /// Whether macOS lets this app control other apps' windows.
    /// With `prompt`, macOS shows its "grant access" dialog if needed.
    static func isTrusted(prompt: Bool) -> Bool {
        // The literal is the value of kAXTrustedCheckOptionPrompt.
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": prompt] as CFDictionary)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
