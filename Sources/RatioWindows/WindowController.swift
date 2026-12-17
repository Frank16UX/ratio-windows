import AppKit
import RatioCore

/// The actions behind the menu items and shortcuts. Each one works on the
/// focused window of the frontmost app.
@MainActor
final class WindowController {
    let locker: RatioLocker

    init(locker: RatioLocker) {
        self.locker = locker
    }

    /// Resize the frontmost window to the largest `ratio` that fits its screen,
    /// keep it on the side it was on, and lock the ratio.
    func fit(_ ratio: AspectRatio) {
        guard let window = target(), let frame = window.frame else { return }
        let area = Screens.visibleFrame(for: frame)
        let placement = RatioMath.nearestPlacement(of: frame, in: area)
        locker.lock(window, ratio: ratio)
        applyRatio(ratio, to: window, placement: placement, in: area)
    }

    /// Move the frontmost window to the left, center or right of its screen.
    /// A ratio-locked window grows back to full height; any other window keeps its size.
    func place(_ placement: Placement) {
        guard let window = target(), let frame = window.frame else { return }
        let area = Screens.visibleFrame(for: frame)
        if let entry = locker.entry(for: window.element) {
            applyRatio(entry.ratio, to: window, placement: placement, in: area)
        } else {
            let size = CGSize(width: min(frame.width, area.width), height: min(frame.height, area.height))
            window.setFrame(RatioMath.frame(size: size, placement: placement, in: area))
        }
    }

    /// Send the frontmost window to the next display (left to right, wrapping around).
    func moveToNextDisplay() {
        guard let window = target(), let frame = window.frame else { return }
        let screens = Screens.visibleFrames
        guard screens.count > 1 else { return }
        let current = Screens.index(for: frame)
        let from = screens[current]
        let to = screens[(current + 1) % screens.count]
        let placement = RatioMath.nearestPlacement(of: frame, in: from)

        if let entry = locker.entry(for: window.element) {
            applyRatio(entry.ratio, to: window, placement: placement, in: to)
        } else {
            let size = CGSize(width: min(frame.width, to.width), height: min(frame.height, to.height))
            window.setFrame(RatioMath.frame(size: size, placement: placement, in: to))
        }
    }

    func unlockFrontmost() {
        guard let window = target() else { return }
        locker.unlock(window.element)
    }

    /// Which ratio, if any, the frontmost window is locked to. Shown in the menu.
    func frontmostLock() -> (window: AXWindow, ratio: AspectRatio?)? {
        guard let window = AXWindow.frontmost() else { return nil }
        return (window, locker.entry(for: window.element)?.ratio)
    }

    // MARK: Helpers

    private func target() -> AXWindow? {
        guard AX.isTrusted(prompt: true) else { return nil }
        guard let window = AXWindow.frontmost() else {
            NSSound.beep()
            return nil
        }
        return window
    }

    private func applyRatio(_ ratio: AspectRatio, to window: AXWindow, placement: Placement, in area: CGRect) {
        let size = RatioMath.largestSize(for: ratio, in: area.size)
        locker.willMove(window.element)
        window.setFrame(RatioMath.frame(size: size, placement: placement, in: area))

        // Some apps refuse a size (a minimum width, for example). If the window came out
        // bigger in one direction, shrink the other direction to get the ratio back.
        if var actual = window.frame, !RatioMath.matches(actual.size, ratio) {
            var fixed = actual.size
            if actual.width > size.width + 1 {
                fixed.height = (actual.width / ratio.value).rounded()
            } else if actual.height > size.height + 1 {
                fixed.width = (actual.height * ratio.value).rounded()
            }
            if fixed != actual.size {
                window.setFrame(RatioMath.frame(size: fixed, placement: placement, in: area))
                actual = window.frame ?? actual
            }
            if !RatioMath.matches(actual.size, ratio) {
                NSLog("RatioWindows: %@ would not take an exact %@ size (got %.0fx%.0f)",
                      window.appName, ratio.label, actual.width, actual.height)
            }
        }
        locker.didMove(window.element, to: window.frame ?? .zero)
    }
}
