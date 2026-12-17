import AppKit
import ApplicationServices
import RatioCore

/// Keeps locked windows at their aspect ratio after the user resizes them.
///
/// macOS has no public API to constrain another app's window while it is being resized
/// (NSWindow.contentAspectRatio only works on your own windows). So this watches each
/// locked window for "resized" notifications through the Accessibility API, waits until
/// the user lets go of the mouse, and then snaps the window back to the ratio.
@MainActor
final class RatioLocker {

    final class Entry {
        let window: AXWindow
        var ratio: AspectRatio
        var lastFrame: CGRect
        var generation = 0
        var ignoreUntil = Date.distantPast

        init(window: AXWindow, ratio: AspectRatio, frame: CGRect) {
            self.window = window
            self.ratio = ratio
            self.lastFrame = frame
        }
    }

    private(set) var entries: [Entry] = []
    private var observers: [pid_t: AXObserver] = [:]

    /// The "Keep ratio when I resize" switch.
    var isEnabled = true

    // MARK: Locking

    func lock(_ window: AXWindow, ratio: AspectRatio) {
        let frame = window.frame ?? .zero
        if let existing = entry(for: window.element) {
            existing.ratio = ratio
            existing.lastFrame = frame
            return
        }
        guard let observer = observer(for: window.pid) else {
            NSLog("RatioWindows: could not watch %@ for resizes", window.appName)
            return
        }
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        AXObserverAddNotification(observer, window.element, kAXWindowResizedNotification as CFString, refcon)
        AXObserverAddNotification(observer, window.element, kAXUIElementDestroyedNotification as CFString, refcon)
        entries.append(Entry(window: window, ratio: ratio, frame: frame))
    }

    func unlock(_ element: AXUIElement) {
        guard let entry = entry(for: element) else { return }
        remove(entry)
    }

    func unlockAll() {
        for entry in entries { remove(entry) }
    }

    func entry(for element: AXUIElement) -> Entry? {
        entries.first { CFEqual($0.window.element, element) }
    }

    /// Call before this app moves or resizes a locked window, so the resulting
    /// "resized" notification is not mistaken for the user dragging it.
    func willMove(_ element: AXUIElement) {
        entry(for: element)?.ignoreUntil = Date().addingTimeInterval(0.4)
    }

    /// Call after this app moved or resized a locked window.
    func didMove(_ element: AXUIElement, to frame: CGRect) {
        entry(for: element)?.lastFrame = frame
    }

    // MARK: Notifications

    fileprivate func handle(_ notification: String, element: AXUIElement) {
        guard let entry = entry(for: element) else { return }

        if notification == kAXUIElementDestroyedNotification {
            remove(entry)
            return
        }
        guard isEnabled, Date() >= entry.ignoreUntil else { return }

        // Resizes arrive many times a second while dragging. Only the newest one acts.
        entry.generation += 1
        let generation = entry.generation

        Task { @MainActor [weak self] in
            // Fighting the user mid-drag makes the window jitter, so wait for the mouse button
            // to come up first. Resizes from shortcuts or other tools land here straight away.
            while NSEvent.pressedMouseButtons & 1 != 0 {
                try? await Task.sleep(nanoseconds: 40_000_000)
                if entry.generation != generation { return }
            }
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard entry.generation == generation else { return }
            self?.correct(entry)
        }
    }

    private func correct(_ entry: Entry) {
        guard let frame = entry.window.frame else {
            remove(entry) // The window is gone or no longer answers.
            return
        }
        if RatioMath.matches(frame.size, entry.ratio) {
            entry.lastFrame = frame
            return
        }
        let area = Screens.visibleFrame(for: frame)
        let size = RatioMath.correctedSize(current: frame.size, previous: entry.lastFrame.size, ratio: entry.ratio, maxSize: area.size)
        var target = RatioMath.anchoredFrame(current: frame, previous: entry.lastFrame, newSize: size)
        target = RatioMath.keepInside(target, area)

        willMove(entry.window.element)
        entry.window.setFrame(target)
        entry.lastFrame = entry.window.frame ?? target
    }

    // MARK: Observers

    private func observer(for pid: pid_t) -> AXObserver? {
        if let existing = observers[pid] { return existing }
        var observer: AXObserver?
        let result = AXObserverCreate(pid, { _, element, notification, refcon in
            guard let refcon else { return }
            let locker = Unmanaged<RatioLocker>.fromOpaque(refcon).takeUnretainedValue()
            let name = notification as String
            Task { @MainActor in locker.handle(name, element: element) }
        }, &observer)
        guard result == .success, let observer else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
        observers[pid] = observer
        return observer
    }

    private func remove(_ entry: Entry) {
        entries.removeAll { $0 === entry }
        let pid = entry.window.pid
        guard let observer = observers[pid] else { return }
        AXObserverRemoveNotification(observer, entry.window.element, kAXWindowResizedNotification as CFString)
        AXObserverRemoveNotification(observer, entry.window.element, kAXUIElementDestroyedNotification as CFString)
        if !entries.contains(where: { $0.window.pid == pid }) {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .defaultMode)
            observers[pid] = nil
        }
    }
}
