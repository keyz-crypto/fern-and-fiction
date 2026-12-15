import XCTest
@testable import FernFiction

final class BrowseFilterTests: XCTestCase {
    private func book(_ id: String, year: Int? = 2000, genre: Genre = .romance, alsoIn: [Genre] = [],
                      audience: Audience? = .adult, spice: SpiceLevel? = .mild, warnings: [String]? = []) -> Book {
        Book(id: id, title: id, author: "A", year: year, genre: genre, alsoIn: alsoIn, audience: audience,
             isbn13: nil, spice: spice, warnings: warnings)
    }

    private func ids(_ books: [Book]) -> [String] { books.map(\.id) }

    /// "Leave out sexual assault" hides books that have it and books nobody has checked, until the reader asks
    /// to see unchecked ones.
    func testLeavingOutAWarningNeverLetsAnUncheckedBookThrough() {
        let catalog = Catalog(books: [
            book("clean", warnings: []),
            book("assault", warnings: ["Sexual assault", "War"]),
            book("unchecked", warnings: nil),
        ], isSample: false)
        var filter = BrowseFilter(leaveOut: ["Sexual assault"])
        XCTAssertEqual(ids(catalog.browse("", filter: filter)), ["clean"])
        filter.showUnreviewed = true
        XCTAssertEqual(ids(catalog.browse("", filter: filter)), ["clean", "unchecked"])
        XCTAssertEqual(filter.unreviewedParts(of: catalog.books[2]), ["warnings"])
    }

    /// A spice filter shows only the ticked levels; an unreviewed book is not "no spice".
    func testSpiceFilterShowsOnlyReviewedLevels() {
        let catalog = Catalog(books: [
            book("none", spice: .noSpice), book("mild", spice: .mild), book("hot", spice: .explicit), book("unknown", spice: nil),
        ], isSample: false)
        XCTAssertEqual(ids(catalog.browse("", filter: BrowseFilter(spice: [.noSpice, .mild]))), ["mild", "none"])
        // All five ticked is the same as none ticked: no spice filter, so unreviewed books stay.
        let all = BrowseFilter(spice: Set(SpiceLevel.allCases))
        XCTAssertFalse(all.needsReviews)
        XCTAssertEqual(catalog.browse("", filter: all).count, 4)
    }

    /// A book matches a cottage it stands in, not only its home cottage.
    func testCottageFilterIncludesBooksAlsoShelvedThere() {
        let catalog = Catalog(books: [
            book("fourth-wing", genre: .romantasy, alsoIn: [.fantasy]), book("dune", genre: .sciFi),
        ], isSample: false)
        XCTAssertEqual(ids(catalog.browse("", filter: BrowseFilter(cottages: [.fantasy]))), ["fourth-wing"])
    }

    func testAudienceFilterHidesUncheckedAudience() {
        let catalog = Catalog(books: [book("adult"), book("ya", audience: .youngAdult), book("unknown", audience: nil)],
                              isSample: false)
        XCTAssertEqual(ids(catalog.browse("", filter: BrowseFilter(audience: .youngAdult))), ["ya"])
    }

    /// Filters apply on top of search.
    func testFiltersNarrowSearchResults() {
        let catalog = Catalog(books: [book("dragon a", spice: .high), book("dragon b", spice: .noSpice), book("cat", spice: .noSpice)],
                              isSample: false)
        XCTAssertEqual(ids(catalog.browse("dragon", filter: BrowseFilter(spice: [.noSpice]))), ["dragon b"])
    }

    /// Unknown years and unreviewed spice sort last, so an unknown never passes for the newest or the mildest.
    func testSortingPutsUnknownsLast() {
        let catalog = Catalog(books: [
            book("a", year: 1990, spice: .high), book("b", year: nil, spice: nil), book("c", year: 2020, spice: .noSpice),
            book("d", year: 2020, spice: .mild),
        ], isSample: false)
        func sorted(_ sort: BrowseSort) -> [String] { ids(catalog.browse("", filter: BrowseFilter(sort: sort))) }
        XCTAssertEqual(sorted(.title), ["a", "b", "c", "d"])
        XCTAssertEqual(sorted(.newest), ["c", "d", "a", "b"])
        XCTAssertEqual(sorted(.oldest), ["a", "c", "d", "b"])
        XCTAssertEqual(sorted(.mildest), ["c", "d", "a", "b"])
        XCTAssertEqual(sorted(.spiciest), ["a", "d", "c", "b"])
    }

    func testCountAndSummary() {
        XCTAssertFalse(BrowseFilter().isActive)
        let filter = BrowseFilter(cottages: [.romance], spice: [.mild], leaveOut: ["Cheating"], audience: .adult, sort: .newest)
        XCTAssertEqual(filter.count, 4)
        XCTAssertEqual(filter.summary, ["Romance", "Spice: Mild", "Without Cheating", "Written for: Adult", "Newest first"])
    }

    /// On the sample shelf nothing is reviewed, so a spice filter lists nothing until unreviewed books are shown.
    func testSampleShelfNeedsUnreviewedBooksShown() {
        let sample = Catalog.sample()
        var filter = BrowseFilter(spice: [.noSpice, .mild])
        XCTAssertTrue(sample.browse("", filter: filter).isEmpty)
        filter.showUnreviewed = true
        XCTAssertEqual(sample.browse("", filter: filter).count, sample.books.count)
    }

    /// The app's warning list is the approved one the database is seeded with, name for name and in order.
    func testWarningVocabularyMatchesTheDatabase() throws {
        let migration = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("supabase/migrations/20261214120000_warning_vocabulary.sql")
        let sql = try String(contentsOf: migration, encoding: .utf8)
        let row = try NSRegularExpression(pattern: #"\('[a-z-]+',\s+'((?:[^']|'')+)',\s+'[a-z-]+',\s+\d+,"#)
        let names = row.matches(in: sql, range: NSRange(sql.startIndex..., in: sql)).map {
            String(sql[Range($0.range(at: 1), in: sql)!]).replacingOccurrences(of: "''", with: "'")
        }
        XCTAssertEqual(names.count, 28)
        XCTAssertEqual(WarningVocabulary.all, names)
    }

    /// Browse searches once with unreviewed books let in, then keeps the reviewed matches: the same list, in the same
    /// order, as searching with the filter itself, for every sort.
    func testOneWiderSearchGivesTheSameList() {
        let books = [
            book("a", year: 1990, spice: .high, warnings: ["War"]),
            book("b", year: nil, spice: nil, warnings: nil),
            book("c", year: 2020, spice: .noSpice, warnings: []),
            book("d", year: 2001, audience: nil, spice: .mild, warnings: ["Cheating"]),
            book("e", year: 1950, genre: .horror, spice: nil, warnings: []),
        ]
        let catalog = Catalog(books: books, isSample: false)
        for sort in BrowseSort.allCases {
            for filter in [BrowseFilter(sort: sort), BrowseFilter(spice: [.noSpice, .mild], sort: sort),
                           BrowseFilter(leaveOut: ["War"], audience: .adult, sort: sort),
                           BrowseFilter(cottages: [.horror], spice: [.high], showUnreviewed: true, sort: sort)] {
                let direct = catalog.browse("", filter: filter)
                let viaWider = catalog.browse("", filter: filter.withUnreviewed).filter(filter.matches)
                XCTAssertEqual(viaWider.map(\.id), direct.map(\.id), "\(filter)")
            }
        }
    }
}
