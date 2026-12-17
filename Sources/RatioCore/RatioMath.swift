import CoreGraphics
import Foundation

/// A width:height aspect ratio such as 16:9.
public struct AspectRatio: Hashable {
    public let width: Double
    public let height: Double
    /// A friendly name shown instead of the numbers, for presets named after a device.
    public let name: String?

    public init(_ width: Double, _ height: Double, name: String? = nil) {
        precondition(width > 0 && height > 0, "Aspect ratio parts must be positive")
        self.width = width
        self.height = height
        self.name = name
    }

    /// width / height
    public var value: CGFloat { CGFloat(width / height) }

    /// "16:10", or the preset's name, such as "Macbook Pro Screen".
    public var label: String { name ?? "\(Int(width)):\(Int(height))" }

    /// The 14" MacBook Pro (M4) at its default scaled resolution, 1512×982 points
    /// (3024×1964 pixels, about 1.54:1). Slightly taller than 16:10 because the
    /// panel includes the notch area.
    public static let macBookPro14 = AspectRatio(1512, 982, name: "Macbook Pro Screen")

    /// In shortcut order: ⌃⌥⇧ 1 is the first one.
    public static let presets: [AspectRatio] = [
        AspectRatio(16, 9),
        AspectRatio(9, 16),
        AspectRatio(4, 3),
        AspectRatio(3, 4),
        AspectRatio(1, 1),
        AspectRatio(16, 10),
        macBookPro14,
    ]
}

/// Where a window sits horizontally inside its screen's usable area.
/// Vertically it is always centered (a ratio-fitted window usually fills the height anyway).
public enum Placement: String, CaseIterable {
    case left, center, right
}

/// All rectangles here use the Accessibility coordinate space:
/// origin at the top-left of the main display, y grows downward.
public enum RatioMath {

    /// The largest size with `ratio` that fits inside `bounds`.
    /// On a 3440×1415 usable area, 16:9 gives 2515×1415 (full height).
    public static func largestSize(for ratio: AspectRatio, in bounds: CGSize) -> CGSize {
        guard bounds.width > 0, bounds.height > 0 else { return .zero }
        let r = ratio.value
        if bounds.width / bounds.height > r {
            // Area is wider than the ratio: height is the limit.
            let h = bounds.height
            return CGSize(width: (h * r).rounded(.down), height: h.rounded(.down))
        } else {
            // Area is taller than the ratio: width is the limit.
            let w = bounds.width
            return CGSize(width: w.rounded(.down), height: (w / r).rounded(.down))
        }
    }

    /// A frame of `size` placed inside `area`.
    public static func frame(size: CGSize, placement: Placement, in area: CGRect) -> CGRect {
        let y = (area.minY + (area.height - size.height) / 2).rounded()
        let x: CGFloat
        switch placement {
        case .left: x = area.minX
        case .right: x = area.maxX - size.width
        case .center: x = (area.minX + (area.width - size.width) / 2).rounded()
        }
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    /// Which third of `area` the window's center is in. Used to keep a window
    /// on the side it already lives on when its ratio changes.
    public static func nearestPlacement(of frame: CGRect, in area: CGRect) -> Placement {
        let third = area.width / 3
        let cx = frame.midX
        if cx < area.minX + third { return .left }
        if cx > area.maxX - third { return .right }
        return .center
    }

    /// True when `size` already has `ratio`, give or take `tolerance` points.
    /// Apps round sizes, so an exact match is rare.
    public static func matches(_ size: CGSize, _ ratio: AspectRatio, tolerance: CGFloat = 2) -> Bool {
        guard size.height > 0 else { return false }
        return abs(size.width - size.height * ratio.value) <= tolerance
    }

    /// After the user resized a window from `previous` to `current`, the size that
    /// restores `ratio`. The dimension the user changed most (relative to before) wins,
    /// and the other one follows. The result never exceeds `maxSize`.
    public static func correctedSize(current: CGSize, previous: CGSize, ratio: AspectRatio, maxSize: CGSize) -> CGSize {
        let r = ratio.value
        let dw = previous.width > 0 ? abs(current.width - previous.width) / previous.width : 1
        let dh = previous.height > 0 ? abs(current.height - previous.height) / previous.height : 0
        var size: CGSize
        if dw >= dh {
            size = CGSize(width: current.width, height: current.width / r)
        } else {
            size = CGSize(width: current.height * r, height: current.height)
        }
        if size.width > maxSize.width || size.height > maxSize.height {
            size = largestSize(for: ratio, in: maxSize)
        }
        return CGSize(width: size.width.rounded(), height: size.height.rounded())
    }

    /// Places `newSize` so the edges the user did not drag stay where they are.
    /// Dragging the left edge keeps the right edge fixed; dragging the top keeps the bottom.
    public static func anchoredFrame(current: CGRect, previous: CGRect, newSize: CGSize) -> CGRect {
        var x = current.minX
        var y = current.minY
        if abs(current.maxX - previous.maxX) < 1, abs(current.minX - previous.minX) >= 1 {
            x = current.maxX - newSize.width
        }
        if abs(current.maxY - previous.maxY) < 1, abs(current.minY - previous.minY) >= 1 {
            y = current.maxY - newSize.height
        }
        return CGRect(x: x, y: y, width: newSize.width, height: newSize.height)
    }

    /// Slides `frame` (without resizing) so it sits inside `area` where possible.
    public static func keepInside(_ frame: CGRect, _ area: CGRect) -> CGRect {
        var f = frame
        if f.maxX > area.maxX { f.origin.x = area.maxX - f.width }
        if f.minX < area.minX { f.origin.x = area.minX }
        if f.maxY > area.maxY { f.origin.y = area.maxY - f.height }
        if f.minY < area.minY { f.origin.y = area.minY }
        return f
    }
}
