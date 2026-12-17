import AppKit

/// Screen geometry converted to Accessibility coordinates (top-left origin, y down),
/// so it can be compared with window frames directly.
@MainActor
enum Screens {
    /// AppKit puts the origin at the bottom-left of the main display; Accessibility at its top-left.
    private static var mainHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }

    private static func toAX(_ rect: NSRect) -> CGRect {
        CGRect(x: rect.minX, y: mainHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// Usable area (without menu bar and Dock) of each display, ordered left to right.
    static var visibleFrames: [CGRect] {
        NSScreen.screens
            .map { toAX($0.visibleFrame) }
            .sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
    }

    /// Index into `visibleFrames` of the display holding most of `frame`.
    static func index(for frame: CGRect) -> Int {
        let frames = visibleFrames
        var best = 0
        var bestArea: CGFloat = -1
        for (i, screen) in frames.enumerated() {
            let overlap = screen.intersection(frame)
            let area = overlap.isNull ? 0 : overlap.width * overlap.height
            if area > bestArea {
                bestArea = area
                best = i
            }
        }
        return best
    }

    static func visibleFrame(for frame: CGRect) -> CGRect {
        let frames = visibleFrames
        return frames.isEmpty ? frame : frames[index(for: frame)]
    }
}
