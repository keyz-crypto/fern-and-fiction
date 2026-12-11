import SwiftUI
import XCTest
@testable import FernFiction

final class SeasonTests: XCTestCase {
    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func date(month: Int) -> Date {
        utc.date(from: DateComponents(year: 2026, month: month, day: 15))!
    }

    /// Each month lands in the season a northern reader expects.
    func testNorthernMonths() {
        let expected: [Season] = [.winter, .winter, .spring, .spring, .spring, .summer,
                                  .summer, .summer, .autumn, .autumn, .autumn, .winter]
        for month in 1...12 {
            XCTAssertEqual(Season.at(date(month: month), calendar: utc), expected[month - 1], "month \(month)")
        }
    }

    /// South of the equator every month is the opposite season, and each season still lasts three months.
    func testSouthernMonthsAreOpposite() {
        let opposite: [Season: Season] = [.spring: .autumn, .summer: .winter, .autumn: .spring, .winter: .summer]
        var counts: [Season: Int] = [:]
        for month in 1...12 {
            let north = Season.at(date(month: month), calendar: utc)
            let south = Season.at(date(month: month), calendar: utc, southern: true)
            XCTAssertEqual(south, opposite[north], "month \(month)")
            counts[south, default: 0] += 1
        }
        XCTAssertEqual(counts.values.sorted(), [3, 3, 3, 3])
    }

    /// The launch override pins a season for screenshots, and a bad value falls back to the calendar.
    func testOverride() {
        defer { UserDefaults.standard.removeObject(forKey: "season") }
        UserDefaults.standard.set("autumn", forKey: "season")
        XCTAssertEqual(Season.current, .autumn)
        UserDefaults.standard.set("monsoon", forKey: "season")
        XCTAssertEqual(Season.current, Season.at(Date(), southern: Season.southernRegions.contains(Locale.current.region?.identifier ?? "")))
    }

    /// Each season shows its sign: flowers in spring, turned trees in autumn, snow in winter; summer is plain.
    func testSeasonsLookDifferent() {
        for dusk in [false, true] {
            XCTAssertFalse(Valley.of(.spring, atDusk: dusk).flowers.isEmpty)
            XCTAssertFalse(Valley.of(.autumn, atDusk: dusk).treeTints.isEmpty)
            XCTAssertNotNil(Valley.of(.winter, atDusk: dusk).snow)
            let summer = Valley.of(.summer, atDusk: dusk)
            XCTAssert(summer.flowers.isEmpty && summer.treeTints.isEmpty && summer.snow == nil)
        }
    }
}

final class CottageInteriorTests: XCTestCase {
    /// The shelf shows one spine per book while they fit: spines never overlap, stay inside the room's
    /// insets, stand on the shelf, and only drop off the end when the shelf is full.
    func testSpinesFitTheShelf() {
        forAll("spines fit the shelf", cases: 400, { rng, _ in
            (Int(rng.next() % 60), CGFloat(280 + Int(rng.next() % 1100)))
        }) { count, width in
            let shelf: CGFloat = 180
            let spines = CottageInterior.spines(count: count, width: width, shelfTop: shelf)
            if spines.count > count { return "\(spines.count) spines for \(count) books" }
            for (a, b) in zip(spines, spines.dropFirst()) where a.maxX > b.minX { return "spines overlap at \(b.minX)" }
            if let last = spines.last, last.maxX > width - CottageInterior.inset { return "spine runs past the shelf" }
            if spines.contains(where: { $0.minX < CottageInterior.inset || $0.maxY != shelf }) { return "spine off the shelf" }
            // A short row means the next spine would not have fitted.
            if spines.count < count, let last = spines.last, last.maxX + 3 + 22 <= width - CottageInterior.inset {
                return "shelf stopped early with room left"
            }
            return nil
        }
    }

    /// A trail's sample shelf (one or two books) always shows every book on the narrowest phone.
    func testSmallTrailsShowEveryBook() {
        for count in 0...12 {
            XCTAssertEqual(CottageInterior.spines(count: count, width: 320, shelfTop: 180).count, count)
        }
    }
}
