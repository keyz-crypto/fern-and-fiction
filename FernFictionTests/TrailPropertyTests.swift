import SwiftUI
import XCTest
@testable import FernFiction

// MARK: Path geometry helpers

/// One cubic Bézier piece of a path. Lines and quadratic curves are raised to cubics, which draw the same curve.
struct Cubic {
    let p0, c1, c2, p3: CGPoint

    func at(_ t: CGFloat) -> CGPoint {
        let u = 1 - t
        let a = u * u * u, b = 3 * u * u * t, c = 3 * u * t * t, d = t * t * t
        return CGPoint(x: a * p0.x + b * c1.x + c * c2.x + d * p3.x,
                       y: a * p0.y + b * c1.y + c * c2.y + d * p3.y)
    }

    func samples(_ n: Int = 48) -> [CGPoint] { (0...n).map { at(CGFloat($0) / CGFloat(n)) } }
}

private func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
    CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
}

/// The path's subpaths (one per move), each as a list of cubic pieces.
func subpaths(_ path: Path) -> [[Cubic]] {
    var result: [[Cubic]] = [], current: [Cubic] = [], pen = CGPoint.zero
    path.forEach { element in
        switch element {
        case .move(let to):
            if !current.isEmpty { result.append(current) }
            current = []; pen = to
        case .line(let to):
            current.append(Cubic(p0: pen, c1: lerp(pen, to, 1 / 3), c2: lerp(pen, to, 2 / 3), p3: to)); pen = to
        case .quadCurve(let to, let c):
            current.append(Cubic(p0: pen, c1: lerp(pen, c, 2 / 3), c2: lerp(to, c, 2 / 3), p3: to)); pen = to
        case .curve(let to, let c1, let c2):
            current.append(Cubic(p0: pen, c1: c1, c2: c2, p3: to)); pen = to
        case .closeSubpath:
            break
        }
    }
    if !current.isEmpty { result.append(current) }
    return result
}

private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

/// Shortest distance from `p` to a polyline.
private func distance(_ p: CGPoint, toPolyline pts: [CGPoint]) -> CGFloat {
    zip(pts, pts.dropFirst()).map { a, b -> CGFloat in
        let ab = CGPoint(x: b.x - a.x, y: b.y - a.y), ap = CGPoint(x: p.x - a.x, y: p.y - a.y)
        let len2 = ab.x * ab.x + ab.y * ab.y
        let t = len2 == 0 ? 0 : max(0, min(1, (ap.x * ab.x + ap.y * ab.y) / len2))
        return distance(p, CGPoint(x: a.x + ab.x * t, y: a.y + ab.y * t))
    }.min() ?? .infinity
}

/// Every iPhone and iPad width the village is laid out at (narrowest: 320 pt in iPad Slide Over).
enum Widths {
    static let devices: [CGFloat] = [320, 375, 390, 393, 402, 414, 428, 430, 440, 744, 768, 820, 834, 1024, 1366]
    static func random(_ rng: inout SeededRandom) -> CGFloat { CGFloat(Double.random(in: 320...1366, using: &rng)) }
}

/// A layout at a random width and a random signboard height (standard text up to past the largest accessibility size).
private func randomLayout(_ rng: inout SeededRandom) -> TrailLayout {
    TrailLayout(width: Widths.random(&rng), boardHeight: CGFloat(Double.random(in: 40...260, using: &rng)))
}

/// SwiftUI stores path points in single precision, so geometry compares to a thousandth of a point.
private let tolerance: CGFloat = 1e-3

/// Half the trail's 4 pt stroke.
private let strokeHalf: CGFloat = 2

// MARK: Geometry that needs no rendering

final class TrailGeometryTests: XCTestCase {

    /// The trail only ever runs downhill (y strictly increases along it), so it never doubles back
    /// or loops. Proved in INVARIANTS.md; the proof needs spacing − hold ≥ the 50 pt curve handle.
    func testTrailOnlyRunsDownhill() {
        forAll("trail runs downhill", cases: 300, { rng, _ in randomLayout(&rng) }) { layout in
            if layout.spacing - layout.hold < 56 - tolerance { return "spacing − hold is \(layout.spacing - layout.hold)" }
            let pieces = subpaths(layout.trail).flatMap { $0 }
            let ys = pieces.flatMap { $0.samples(64) }.map(\.y)
            for (k, (a, b)) in zip(ys, ys.dropFirst()).enumerated() where b < a - 1e-6 {
                return "y goes back up at sample \(k): \(a) to \(b)"
            }
            return nil
        }
    }

    /// No kinks, forks or hooks: wherever two curves meet, the trail keeps its direction.
    /// (The fixes in f8ad871 and 2772f98 removed cusps and hooks at the junctions.)
    func testTrailJointsAreSmooth() {
        var rng = SeededRandom(seed: Property.seed)
        for width in Widths.devices + (0..<100).map({ _ in Widths.random(&rng) }) {
            let paths = subpaths(TrailLayout(width: width, boardHeight: CGFloat(Double.random(in: 40...260, using: &rng))).trail)
            XCTAssertEqual(paths.count, 1, "the trail is one unbroken line at \(width)")
            for (k, (a, b)) in zip(paths[0], paths[0].dropFirst()).enumerated() {
                XCTAssertLessThan(distance(a.p3, b.p0), tolerance, "gap at joint \(k), width \(width)")
                let out = CGPoint(x: a.p3.x - a.c2.x, y: a.p3.y - a.c2.y)
                let into = CGPoint(x: b.c1.x - b.p0.x, y: b.c1.y - b.p0.y)
                let lo = hypot(out.x, out.y), li = hypot(into.x, into.y)
                XCTAssertGreaterThan(lo * li, 0, "zero-length handle at joint \(k), width \(width)")
                let sine = (out.x * into.y - out.y * into.x) / (lo * li)
                let cosine = (out.x * into.x + out.y * into.y) / (lo * li)
                XCTAssertLessThan(abs(sine), 1e-5, "kink at joint \(k), width \(width)")
                XCTAssertGreaterThan(cosine, 0, "the trail reverses at joint \(k), width \(width)")
            }
        }
    }

    /// Each side path leaves from the trail itself, heads steadily toward its cottage, and ends at the door.
    func testSidePathsBranchFromTheTrailToTheirDoor() {
        forAll("side paths", cases: 200, { rng, _ in randomLayout(&rng) }) { layout in
            let trail = subpaths(layout.trail).flatMap { $0 }.flatMap { $0.samples(96) }
            let spurs = subpaths(layout.spurs)
            guard spurs.count == Genre.allCases.count else { return "\(spurs.count) side paths for \(Genre.allCases.count) cottages" }
            for (i, spur) in spurs.enumerated() {
                let start = spur.first!.p0, end = spur.last!.p3, door = layout.door(i)
                let gap = distance(start, toPolyline: trail)
                if gap > 0.5 { return "side path \(i) starts \(gap) pt off the trail" }
                if distance(end, door) > tolerance { return "side path \(i) misses its door by \(distance(end, door)) pt" }
                let xs = spur.flatMap { $0.samples() }.map(\.x)
                let toward: CGFloat = door.x < start.x ? -1 : 1
                if zip(xs, xs.dropFirst()).contains(where: { ($1 - $0) * toward < -tolerance }) {
                    return "side path \(i) turns back on itself"
                }
            }
            return nil
        }
    }

    /// Each house is drawn on its map point, with its door beside the wall facing the trail, at every
    /// width from 320 pt up. The on-screen clamp only engages below 304 pt.
    func testHousesSitOnTheirMapPoints() {
        forAll("houses on their points", cases: 300, { rng, _ in Widths.random(&rng) }) { width in
            let layout = TrailLayout(width: width)
            for i in Genre.allCases.indices {
                let rect = layout.houseRect(i), point = layout.house(i), door = layout.door(i)
                if abs(rect.midX - point.x) > tolerance { return "house \(i) is drawn \(rect.midX - point.x) pt off its point" }
                let origin = layout.markerOrigin(i)
                if origin.x < 0 || origin.x + TrailLayout.markerWidth > width { return "marker \(i) runs off screen" }
                let wall = layout.isLeft(i) ? rect.maxX : rect.minX
                let outside = (door.x - wall) * (layout.isLeft(i) ? 1 : -1)
                if !(0...8).contains(outside) { return "door \(i) is \(outside) pt from its wall" }
                if !(rect.minY...rect.maxY).contains(door.y) { return "door \(i) is above or below its house" }
            }
            return nil
        }
        // The narrowest width at which no house is pulled off its point, found by bisection.
        var lo: CGFloat = 200, hi: CGFloat = 320
        for _ in 0..<40 {
            let mid = (lo + hi) / 2, layout = TrailLayout(width: mid)
            let clamped = Genre.allCases.indices.contains { abs(layout.houseRect($0).midX - layout.house($0).x) > 1e-9 }
            if clamped { lo = mid } else { hi = mid }
        }
        print("INVARIANT houses stay on their map points from \(String(format: "%.1f", hi)) pt wide")
        XCTAssertLessThan(hi, 320)
    }

    /// The trail and side paths never cut through a house; side paths stop at the door.
    func testTrailNeverCrossesAHouse() {
        for width in Widths.devices {
            let layout = TrailLayout(width: width)
            let points = subpaths(layout.trail).flatMap { $0 }.flatMap { $0.samples(96) }
                + subpaths(layout.spurs).flatMap { $0 }.flatMap { $0.samples(96) }
            for i in Genre.allCases.indices {
                let house = layout.houseRect(i).insetBy(dx: -strokeHalf, dy: -strokeHalf)
                XCTAssertFalse(points.contains { house.contains($0) }, "the trail crosses house \(i) at \(width)")
            }
        }
    }
}

// MARK: Signboards, measured at every text size

@MainActor
final class SignboardLayoutTests: XCTestCase {

    /// The size SwiftUI gives a cottage's signboard at a text size, for the widest label it can show.
    private func boardSize(_ genre: Genre, _ type: DynamicTypeSize) -> CGSize {
        var size = CGSize.zero
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(type))
        for count in [1, 99, 1000] {
            let host = UIHostingController(rootView: Signboard(genre: genre, count: count).environment(\.dynamicTypeSize, type))
            traits.performAsCurrent {
                let s = host.sizeThatFits(in: CGSize(width: TrailLayout.markerWidth, height: 2000))
                size = CGSize(width: max(size.width, min(s.width, TrailLayout.markerWidth)), height: max(size.height, s.height))
            }
        }
        return size
    }

    private lazy var boards: [DynamicTypeSize: [Genre: CGSize]] = {
        var out: [DynamicTypeSize: [Genre: CGSize]] = [:]
        for type in DynamicTypeSize.allCases {
            out[type] = Dictionary(uniqueKeysWithValues: Genre.allCases.map { ($0, boardSize($0, type)) })
        }
        return out
    }()

    /// Problems at one text size and width, or none. Covers the bug fixed in a10ff74 (the trail ran through
    /// the signposts) and the stacking of one cottage's board onto the next cottage.
    private func problems(_ type: DynamicTypeSize, _ width: CGFloat) -> [String] {
        // The app measures its tallest board and lays the trail out around it; do the same.
        let layout = TrailLayout(width: width, boardHeight: boards[type]!.values.map(\.height).max()!)
        let points = subpaths(layout.trail).flatMap { $0 }.flatMap { $0.samples(96) }
            + subpaths(layout.spurs).flatMap { $0 }.flatMap { $0.samples(96) }
        var found: [String] = []
        for (i, genre) in Genre.allCases.enumerated() {
            let board = layout.boardRect(i, size: boards[type]![genre]!)
            let clearance = board.insetBy(dx: -strokeHalf - 2, dy: -strokeHalf - 2)
            if let hit = points.first(where: { clearance.contains($0) }) {
                found.append("trail touches the \(genre.name) board at (\(Int(hit.x)), \(Int(hit.y)))")
            }
            // The board and its post must end above the next cottage's house and pin (they overlap sideways on phones).
            if i + 1 < Genre.allCases.count {
                let bottom = board.maxY + TrailLayout.postHeight
                let nextTop = layout.houseRect(i + 1).minY - TrailLayout.pinRise
                let next = layout.markerOrigin(i + 1).x
                let sideways = max(board.minX, next) < min(board.maxX, next + TrailLayout.markerWidth)
                if sideways && bottom > nextTop {
                    found.append("the \(genre.name) board reaches \(Int(bottom - nextTop)) pt into the next cottage")
                }
            }
        }
        return found
    }

    func testTrailAndCottagesStayClearAtEveryTextSize() {
        for type in DynamicTypeSize.allCases {
            let sizes = Genre.allCases.map { boards[type]![$0]! }
            print("MEASURE \(type): boards up to \(Int(sizes.map(\.width).max()!)) x \(Int(sizes.map(\.height).max()!)) pt")
        }
        var rng = SeededRandom(seed: Property.seed)
        let widths = Widths.devices + (0..<25).map { _ in Widths.random(&rng) }
        var firstBroken: DynamicTypeSize?
        for type in DynamicTypeSize.allCases {
            let broken = widths.flatMap { w in problems(type, w).map { "\(Int(w)) pt: \($0)" } }
            if broken.isEmpty { continue }
            firstBroken = firstBroken ?? type
            print("COUNTEREXAMPLE at \(type) (seed \(Property.seed)):\n  " + broken.prefix(6).joined(separator: "\n  "))
        }
        print("INVARIANT map clear at every text size up to \(firstBroken.map { "but not including \($0)" } ?? "the largest")")
        // The map has to hold at every text size, accessibility sizes included.
        for type in DynamicTypeSize.allCases {
            XCTAssertEqual(widths.flatMap { problems(type, $0) }, [], "map breaks at \(type)")
        }
    }
}
