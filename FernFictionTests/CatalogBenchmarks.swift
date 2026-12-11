import XCTest
@testable import FernFiction

/// Times the indexed catalog against the reference (the original filter-and-sort code) on the same books.
/// Prints `BENCH` lines into the test log. CI runs the Debug build, so absolute times are pessimistic;
/// the ratios are what matter.
///
/// Off by default: at 20,000 books the reference code takes about 21 minutes on CI, nearly the whole test run.
/// Run it with the workflow's "Run benchmarks" option, or set RUN_BENCHMARKS=1 on the test scheme.
final class CatalogBenchmarks: XCTestCase {

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["RUN_BENCHMARKS"] == "1",
                          "Benchmarks are off; set RUN_BENCHMARKS=1 to run them")
    }

    private func fastest(_ runs: Int = 5, _ work: () -> Void) -> Double {
        var best = Double.infinity
        for _ in 0..<runs {
            let start = DispatchTime.now().uptimeNanoseconds
            work()
            best = min(best, Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6)
        }
        return best
    }

    private func report(_ name: String, _ slow: Double, _ fast: Double) {
        print(String(format: "BENCH %@: reference %.3f ms, indexed %.3f ms, %.0fx faster", name, slow, fast, slow / max(fast, 1e-6)))
    }

    func testCatalogSpeed() {
        for count in [2_000, 20_000] {
            var rng = SeededRandom(seed: 42)
            let books = (0..<count).map { Gen.book(id: "b\($0)", size: 12, &rng) }
            let queries = (0..<100).map { i -> String in
                i.isMultiple(of: 2) ? Gen.queryFinding(books[i * 7 % count], &rng) : Gen.text(maxLength: 3, &rng)
            }

            var fast: Catalog!
            let build = fastest(3) { fast = Catalog(books: books, isSample: false) }
            print(String(format: "BENCH build index for %d books: %.3f ms (once, at load)", count, build))
            let slow = ReferenceCatalog(books: books)

            // One village redraw asks every cottage for its books.
            report("village redraw, \(count) books",
                   fastest { for g in Genre.allCases { _ = slow.books(in: g) } },
                   fastest { for g in Genre.allCases { _ = fast.books(in: g) } })

            // Typing into Browse: one search per keystroke.
            report("100 searches, \(count) books",
                   fastest(3) { for q in queries { _ = slow.search(q) } },
                   fastest(3) { for q in queries { _ = fast.search(q) } })

            // Opening Browse with an empty search box.
            report("empty search, \(count) books",
                   fastest { _ = slow.search("") },
                   fastest { _ = fast.search("") })
        }
    }
}
