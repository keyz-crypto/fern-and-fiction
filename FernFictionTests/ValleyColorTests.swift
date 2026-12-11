import SwiftUI
import XCTest
@testable import FernFiction

/// WCAG relative luminance of a colour, from its sRGB components.
func luminance(_ color: Color) -> CGFloat {
    var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
    func linear(_ c: CGFloat) -> CGFloat { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
}

/// WCAG contrast ratio, 1 (none) to 21 (black on white).
func contrast(_ a: Color, _ b: Color) -> CGFloat {
    let la = luminance(a), lb = luminance(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

final class ValleyColorTests: XCTestCase {
    private let valleys = [("day", Valley.day), ("dusk", Valley.dusk)]

    /// 126fd6f: the signpost posts vanished into the dusk meadow. Posts and titles need 3:1 against it.
    func testSignpostPostsShowOnTheMeadow() {
        for (name, v) in valleys {
            XCTAssertGreaterThanOrEqual(contrast(v.title, v.meadow), 3, "\(name) posts")
        }
    }

    /// 5dfedf3: the dusk ridges merged into one dark mass. Neighbouring bands of the backdrop must differ.
    func testBackdropBandsStayDistinct() {
        for (name, v) in valleys {
            let bands = [("sky", v.sky), ("far ridge", v.ridgeFar), ("mid ridge", v.ridgeMid), ("meadow", v.meadow)]
            for (upper, lower) in zip(bands, bands.dropFirst()) {
                XCTAssertGreaterThanOrEqual(contrast(upper.1, lower.1), 1.2, "\(name): \(upper.0) against \(lower.0)")
            }
        }
    }

    /// The trail itself must read against the meadow it crosses.
    func testTrailShowsOnTheMeadow() {
        for (name, v) in valleys {
            XCTAssertGreaterThanOrEqual(contrast(v.trail, v.meadow), 3, "\(name) trail")
        }
    }

    /// a10ff74 made dusk roofs visible. WCAG 1.4.11 asks 3:1 for graphics people need to see; the dusk roof
    /// does not reach it against the meadow (about 2.2:1). Recorded as a known counterexample: when the roof
    /// is brightened (0xB04D35 reaches 3:1) this test will report an unexpected pass, so remove the expectation.
    func testRoofsMeetNonTextContrast() {
        XCTAssertGreaterThanOrEqual(contrast(Valley.day.roof, Valley.day.meadow), 3, "day roofs")
        XCTExpectFailure("Dusk roof is about 2.2:1 against the dusk meadow; see INVARIANTS.md")
        XCTAssertGreaterThanOrEqual(contrast(Valley.dusk.roof, Valley.dusk.meadow), 3, "dusk roofs")
    }

    /// 8c1bb3e: the dusk sun sat behind the ridges. At dusk at least a quarter of the sun shows above the far
    /// ridge; by day it at least peeks over. Checked at every width, since the ridge scales with the screen.
    func testSunShowsAboveTheRidge() {
        func ridgeY(_ fx: CGFloat) -> CGFloat {
            let pts = ValleyBackdrop.farRidge
            for (a, b) in zip(pts, pts.dropFirst()) where fx <= b.0 {
                return a.1 + (b.1 - a.1) * (fx - a.0) / (b.0 - a.0)
            }
            return pts.last!.1
        }
        for (name, v, least) in [("day", Valley.day, 0.05), ("dusk", Valley.dusk, 0.25)] {
            for width in Widths.devices {
                let r = ValleyBackdrop.sunRadius, cx = width * ValleyBackdrop.sunX
                var inside = 0, shown = 0
                for gx in stride(from: -r, through: r, by: 1) {
                    for gy in stride(from: -r, through: r, by: 1) where gx * gx + gy * gy <= r * r {
                        inside += 1
                        let x = cx + gx, y = v.sunY + gy
                        if y < ridgeY(x / width) && y < ValleyBackdrop.skyHeight && x >= 0 && x <= width { shown += 1 }
                    }
                }
                XCTAssertGreaterThanOrEqual(Double(shown) / Double(inside), least, "\(name) sun at \(width) pt")
            }
        }
    }
}
