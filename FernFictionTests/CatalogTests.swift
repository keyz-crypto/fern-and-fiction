import XCTest
@testable import FernFiction

final class CatalogTests: XCTestCase {
    func testSampleLoadsEveryBook() {
        let catalog = Catalog.sample(bundle: Bundle(for: Catalog.self))
        XCTAssertNil(catalog.loadError)
        XCTAssertTrue(catalog.isSample)
        XCTAssertEqual(catalog.books.count, 16)
        XCTAssertEqual(Set(catalog.books.map(\.id)).count, 16, "Book ids must be unique")
    }

    func testEveryCottageHasABook() {
        let catalog = Catalog.sample(bundle: Bundle(for: Catalog.self))
        for genre in Genre.allCases {
            XCTAssertFalse(catalog.books(in: genre).isEmpty, "\(genre.name) cottage is empty")
        }
    }

    /// Every spice level tells readers what it means on the page, each in its own words (REVIEWING.md's scale).
    func testEverySpiceLevelSaysWhatItMeans() {
        let meanings = SpiceLevel.allCases.map(\.meaning)
        XCTAssertEqual(SpiceLevel.allCases.count, 5)
        XCTAssertFalse(meanings.contains { $0.trimmingCharacters(in: .whitespaces).isEmpty })
        XCTAssertEqual(Set(meanings).count, meanings.count)
    }

    /// Open Library's cover first, Google's only as an https books.google.com address, and the description credits
    /// the site it came from.
    func testCoverFallsBackToGoogleAndDescriptionsCreditTheirSource() throws {
        func book(_ json: String) throws -> Book {
            try JSONDecoder().decode(Book.self, from: Data(#"{"id":"x","title":"X","author":"A","genre":"romance",\#(json)}"#.utf8))
        }
        let google = "https://books.google.com/books/content?id=x"
        XCTAssertEqual(try book(#""cover_id":7,"google_cover_url":"\#(google)""#).coverURL?.host(), "covers.openlibrary.org")
        XCTAssertEqual(try book(#""google_cover_url":"\#(google)""#).coverURL?.absoluteString, google)
        XCTAssertNil(try book(#""google_cover_url":"http://books.google.com/books/content?id=x""#).coverURL)
        XCTAssertNil(try book(#""google_cover_url":"https://example.com/books/x.jpg""#).coverURL)
        XCTAssertEqual(try book(#""description":"D","description_source":"google_books""#).descriptionCredit,
                       "Description from Google Books")
        XCTAssertEqual(try book(#""description":"D""#).descriptionCredit, "Description from Open Library")
    }

    func testUnreviewedIsNeverShownAsNone() throws {
        let json = """
        [{"id":"a","title":"A","author":"X","year":2000,"genre":"fantasy","isbn13":null,"spice":null,"warnings":null},
         {"id":"b","title":"B","author":"Y","year":2001,"genre":"romance","isbn13":"9780000000000","spice":0,"warnings":[]}]
        """
        let books = try Catalog.decode(Data(json.utf8))
        XCTAssertEqual(books[0].spiceLabel, Book.notReviewed)
        XCTAssertEqual(books[0].warningsLabel, Book.notReviewed)
        XCTAssertEqual(books[1].spice, SpiceLevel.noSpice)
        XCTAssertEqual(books[1].spiceLabel, "No spice")
        XCTAssertEqual(books[1].warningsLabel, "None noted")
    }

    func testSearchMatchesTitleAndAuthorIgnoringCaseAndAccents() {
        let catalog = Catalog.sample(bundle: Bundle(for: Catalog.self))
        XCTAssertEqual(catalog.search("dune").map(\.id), ["dune"])
        XCTAssertEqual(catalog.search("le guin").count, 2)
        XCTAssertEqual(catalog.search("bronte").map(\.id), ["jane-eyre"])
        XCTAssertEqual(catalog.search("  ").count, catalog.books.count)
    }
}
