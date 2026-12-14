import UIKit
import XCTest
@testable import FernFiction

/// Read, borrow or buy: each link searches its site, by ISBN when there is one, else by title and author.
final class BookLinksTests: XCTestCase {

    func book(isbn: String?, title: String = "Dune", author: String = "Frank Herbert") -> Book {
        Book(id: "x", title: title, author: author, year: nil, genre: .sciFi, alsoIn: [], audience: nil,
             isbn13: isbn, spice: nil, warnings: nil)
    }

    func testLinksSearchByISBN() {
        let links = book(isbn: "9780441172719").links
        XCTAssertEqual(links.map(\.kind), [.library, .openLibrary, .bookshop], "library first, buying last")
        XCTAssertEqual(links.map(\.url.absoluteString), [
            "https://search.worldcat.org/search?q=bn:9780441172719",
            "https://openlibrary.org/isbn/9780441172719",
            "https://bookshop.org/search?keywords=9780441172719",
        ])
    }

    func testWithoutAnISBNLinksSearchByTitleAndAuthor() {
        let links = book(isbn: nil, title: "Brontë & Co?", author: "A. Writer").links
        for link in links {
            let items = URLComponents(url: link.url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let values = items.compactMap(\.value).joined(separator: " ")
            XCTAssertTrue(values.contains("Brontë & Co?"), "\(link.site): the title survives encoding, \(link.url)")
            XCTAssertTrue(values.contains("A. Writer"), "\(link.site): the author is searched too")
            XCTAssertEqual(link.url.scheme, "https")
        }
    }

    func testEveryLinkSaysWhereItGoes() {
        for link in book(isbn: nil).links {
            XCTAssertFalse(link.title.isEmpty)
            XCTAssertFalse(link.site.isEmpty)
            XCTAssertNotNil(UIImage(systemName: link.symbol), "\(link.symbol) is a real SF Symbol")
        }
    }

    // MARK: The couldn't-update note on Browse

    @MainActor
    func testNoticeSaysWhatIsShownWhenARefreshFails() async throws {
        let failing = FailingSource()
        let sample = CatalogStore(source: failing, cacheURL: nil, sample: CatalogStoreTests.sample)
        XCTAssertNil(sample.notice, "no note before anything has failed")
        await sample.refresh()
        XCTAssertEqual(sample.notice, "Couldn't reach the catalog. Showing the sample shelf.")
        XCTAssertTrue(sample.canRefresh)

        let offline = CatalogStore(source: nil, cacheURL: nil, sample: CatalogStoreTests.sample)
        XCTAssertFalse(offline.canRefresh, "sample-only builds have nothing to pull from")
        XCTAssertNil(offline.notice)
    }
}

private struct FailingSource: CatalogSource {
    func fetchBooks() async throws -> [Book] { throw URLError(.notConnectedToInternet) }
}
