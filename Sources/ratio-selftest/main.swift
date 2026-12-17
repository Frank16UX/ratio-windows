import CoreGraphics
import Foundation
import RatioCore

// Run with: swift run ratio-selftest
// A tiny check of the sizing math. Exits non-zero if anything fails.

var failures = 0

func check(_ name: String, _ actual: CGSize, _ expected: CGSize) {
    if actual == expected {
        print("PASS  \(name): \(Int(actual.width))x\(Int(actual.height))")
    } else {
        failures += 1
        print("FAIL  \(name): got \(actual), expected \(expected)")
    }
}

func check(_ name: String, _ actual: CGRect, _ expected: CGRect) {
    if actual == expected {
        print("PASS  \(name): \(actual)")
    } else {
        failures += 1
        print("FAIL  \(name): got \(actual), expected \(expected)")
    }
}

func check(_ name: String, _ condition: Bool) {
    if condition { print("PASS  \(name)") } else { failures += 1; print("FAIL  \(name)") }
}

// A 3440x1440 ultrawide with a 25pt menu bar: usable area 3440x1415, starting at y=25.
let ultrawide = CGRect(x: 0, y: 25, width: 3440, height: 1415)
let r169 = AspectRatio(16, 9)

check("16:9 fills ultrawide height", RatioMath.largestSize(for: r169, in: ultrawide.size), CGSize(width: 2515, height: 1415))
check("9:16 on ultrawide", RatioMath.largestSize(for: AspectRatio(9, 16), in: ultrawide.size), CGSize(width: 795, height: 1415))
check("4:3 on ultrawide", RatioMath.largestSize(for: AspectRatio(4, 3), in: ultrawide.size), CGSize(width: 1886, height: 1415))
check("1:1 on ultrawide", RatioMath.largestSize(for: AspectRatio(1, 1), in: ultrawide.size), CGSize(width: 1415, height: 1415))
check("16:10 on ultrawide", RatioMath.largestSize(for: AspectRatio(16, 10), in: ultrawide.size), CGSize(width: 2264, height: 1415))
let mbp = AspectRatio.macBookPro14
check("Macbook Pro Screen on ultrawide", RatioMath.largestSize(for: mbp, in: ultrawide.size), CGSize(width: 2178, height: 1415))
check("Macbook Pro Screen keeps 1512x982", RatioMath.matches(CGSize(width: 1512, height: 982), mbp))
check("Macbook Pro Screen is not 16:10", !RatioMath.matches(CGSize(width: 1512, height: 945), mbp))
check("16:10 label", AspectRatio(16, 10).label == "16:10")
check("Macbook Pro label", mbp.label == "Macbook Pro Screen")
check("seven presets, one per ⌃⌥⇧ 1-7", AspectRatio.presets.count == 7)
check("presets end with 16:10 then Macbook Pro", AspectRatio.presets[5] == AspectRatio(16, 10) && AspectRatio.presets[6] == mbp)
// A portrait-ish area makes width the limit.
check("16:9 on a 1000x1200 area", RatioMath.largestSize(for: r169, in: CGSize(width: 1000, height: 1200)), CGSize(width: 1000, height: 562))

let size = CGSize(width: 2515, height: 1415)
check("left placement", RatioMath.frame(size: size, placement: .left, in: ultrawide), CGRect(x: 0, y: 25, width: 2515, height: 1415))
check("right placement", RatioMath.frame(size: size, placement: .right, in: ultrawide), CGRect(x: 925, y: 25, width: 2515, height: 1415))
check("center placement", RatioMath.frame(size: size, placement: .center, in: ultrawide), CGRect(x: 463, y: 25, width: 2515, height: 1415))

// User drags the right edge narrower: width wins, height follows.
let shrunk = RatioMath.correctedSize(current: CGSize(width: 1600, height: 1415), previous: size, ratio: r169, maxSize: ultrawide.size)
check("drag right edge narrower", shrunk, CGSize(width: 1600, height: 900))

// User drags the bottom edge up: height wins, width follows.
let shorter = RatioMath.correctedSize(current: CGSize(width: 2515, height: 720), previous: size, ratio: r169, maxSize: ultrawide.size)
check("drag bottom edge up", shorter, CGSize(width: 1280, height: 720))

// User drags wider than the screen allows: clamp to the largest fit.
let tooWide = RatioMath.correctedSize(current: CGSize(width: 3400, height: 1415), previous: size, ratio: r169, maxSize: ultrawide.size)
check("drag wider than screen", tooWide, CGSize(width: 2515, height: 1415))

// Dragging the left edge keeps the right edge in place.
let prev = CGRect(x: 100, y: 25, width: 1600, height: 900)
let afterLeftDrag = CGRect(x: 500, y: 25, width: 1200, height: 900)
let anchored = RatioMath.anchoredFrame(current: afterLeftDrag, previous: prev, newSize: CGSize(width: 1200, height: 675))
check("left-edge drag keeps right edge", anchored.maxX == prev.maxX && anchored.minY == prev.minY)

check("matches tolerates rounding", RatioMath.matches(CGSize(width: 2515, height: 1415), r169))
check("matches rejects 4:3", !RatioMath.matches(CGSize(width: 1886, height: 1415), r169))

check("nearest placement left", RatioMath.nearestPlacement(of: CGRect(x: 0, y: 25, width: 900, height: 500), in: ultrawide) == .left)
check("nearest placement right", RatioMath.nearestPlacement(of: CGRect(x: 2600, y: 25, width: 800, height: 500), in: ultrawide) == .right)

check("keepInside pulls a window back on screen", RatioMath.keepInside(CGRect(x: 3000, y: 25, width: 1000, height: 500), ultrawide), CGRect(x: 2440, y: 25, width: 1000, height: 500))

print(failures == 0 ? "\nAll checks passed." : "\n\(failures) check(s) failed.")
exit(failures == 0 ? 0 : 1)
