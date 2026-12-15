import XCTest
@testable import FernFiction

/// Reading the Supabase catalog: the rows `catalog_books` returns, the REST requests, and what the app shows when
/// the server answers, fails or has nothing yet. No network: the transport and the source are stand-ins.
final class CatalogStoreTests: XCTestCase {

    /// Two rows shaped exactly as PostgREST returns `catalog_books` (supabase/tests/catalog_test.sql builds them).
    static let rows = """
    [
      {"id":"wuthering-heights","title":"Wuthering Heights","author":"Emily Brontë","year":1847,"genre":"romance",
       "also_in":["literary","historical"],"audience":null,"isbn13":"9780306406157","spice":1,"warnings":["Death"],
       "cover_id":null,"description":null,"tags":[]},
      {"id":"dune","title":"Dune","author":"Frank Herbert","year":null,"genre":"sciFi",
       "also_in":[],"audience":"young_adult","isbn13":null,"spice":null,"warnings":null,
       "cover_id":15166231,"description":"Set on the desert planet Arrakis.","tags":["Space Opera","Chosen One"]}
    ]
    """

    static let config = SupabaseConfig(url: URL(string: "https://abc.supabase.co")!, key: "sb_publishable_test")

    func testDecodesCatalogBooksRows() throws {
        let (books, rows) = try Catalog.decodeRows(Data(Self.rows.utf8))
        XCTAssertEqual(rows, 2)
        XCTAssertEqual(books.map(\.id), ["wuthering-heights", "dune"])
        let wh = books[0]
        XCTAssertEqual(wh.cottages, [.romance, .literary, .historical])
        XCTAssertEqual(wh.spice, .mild)
        XCTAssertEqual(wh.warningsLabel, "Death")
        XCTAssertEqual(wh.audienceLabel, Book.notReviewed)
        let dune = books[1]
        XCTAssertNil(dune.year, "a missing year stays missing")
        XCTAssertEqual(dune.audience, .youngAdult)
        XCTAssertEqual(dune.spiceLabel, Book.notReviewed)
        XCTAssertEqual(dune.warningsLabel, Book.notReviewed, "null warnings are unreviewed, never \"None noted\"")
        XCTAssertEqual(dune.coverURL?.absoluteString, "https://covers.openlibrary.org/b/id/15166231-M.jpg")
        XCTAssertEqual(dune.about, "Set on the desert planet Arrakis.")
        XCTAssertEqual(dune.tags, ["Space Opera", "Chosen One"])
        XCTAssertNil(wh.coverURL, "no cover id, no cover: the row shows the trail blaze")
        XCTAssertNil(wh.about)
    }

    func testSearchFindsMoodsAndTropes() throws {
        let catalog = Catalog(books: try Catalog.decodeRows(Data(Self.rows.utf8)).books, isSample: false)
        XCTAssertEqual(catalog.search("chosen one").map(\.id), ["dune"])
        XCTAssertEqual(catalog.search("SPACE").map(\.id), ["dune"], "tags fold case like titles")
        XCTAssertEqual(catalog.search("bronte").map(\.id), ["wuthering-heights"], "titles and authors still match")
    }

    func testSampleBooksCarryOpenLibraryCovers() {
        let books = Self.sample().books
        XCTAssertGreaterThan(books.filter { $0.coverID != nil }.count, books.count / 2)
        XCTAssertTrue(books.contains { $0.coverID == nil }, "a few have none, so the blaze fallback shows too")
    }

    func testRowsTheAppCannotReadAreSkippedNotFatal() throws {
        let json = """
        [
          {"id":"a","title":"A","author":"X","year":null,"genre":"poetry","also_in":[],"audience":null,
           "isbn13":null,"spice":null,"warnings":null},
          {"id":"b","title":"B","author":"X","year":null,"genre":"fantasy","also_in":["poetry","horror"],
           "audience":null,"isbn13":null,"spice":null,"warnings":null}
        ]
        """
        let (books, rows) = try Catalog.decodeRows(Data(json.utf8))
        XCTAssertEqual(rows, 2)
        XCTAssertEqual(books.map(\.id), ["b"], "a book in a cottage this app doesn't know is skipped")
        XCTAssertEqual(books[0].alsoIn, [.horror], "an unknown other cottage is left out; the book stays")
    }

    func testSelectedColumnsAreTheBookFields() throws {
        // Every field set, since nil fields are left out when encoding.
        let book = Book(id: "a", title: "A", author: "X", year: 2000, genre: .fantasy, alsoIn: [.horror],
                        audience: .adult, isbn13: "9780306406157", spice: .mild, warnings: [],
                        coverID: 15166231, about: "Set on Arrakis.", tags: ["Space Opera"],
                        descriptionSource: "open_library", googleCoverURL: "https://books.google.com/books/content?id=x",
                        pageCount: 412)
        let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(book)) as! [String: Any]
        XCTAssertEqual(Set(SupabaseCatalog.columns.split(separator: ",").map(String.init)), Set(encoded.keys))
    }

    func testRequestReadsTheViewAsAGuest() throws {
        let request = SupabaseCatalog(config: Self.config, pageSize: 500).request(offset: 1000)
        let parts = try XCTUnwrap(URLComponents(url: request.url!, resolvingAgainstBaseURL: false))
        XCTAssertEqual(parts.host, "abc.supabase.co")
        XCTAssertEqual(parts.path, "/rest/v1/catalog_books")
        let query = Dictionary(uniqueKeysWithValues: (parts.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(query, ["select": SupabaseCatalog.columns, "order": "id.asc", "limit": "500", "offset": "1000"])
        XCTAssertEqual(request.value(forHTTPHeaderField: "apikey"), "sb_publishable_test")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"), "no Authorization header: read as a guest")
    }

    func testFetchesPageByPageUntilAShortPage() async throws {
        let row = { (id: String) in
            """
            {"id":"\(id)","title":"\(id)","author":"X","year":null,"genre":"fantasy","also_in":[],"audience":null,
             "isbn13":null,"spice":null,"warnings":null}
            """
        }
        let pages = [[row("a"), row("b")], [row("c"), row("d")], [row("e")]]
        let offsets = Recorder<Int>()
        var source = SupabaseCatalog(config: Self.config, pageSize: 2)
        source.transport = { request in
            let offset = Int(URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!
                .queryItems!.first { $0.name == "offset" }!.value!)!
            offsets.append(offset)
            let body = "[" + pages[offset / 2].joined(separator: ",") + "]"
            return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        let books = try await source.fetchBooks()
        XCTAssertEqual(books.map(\.id), ["a", "b", "c", "d", "e"])
        XCTAssertEqual(offsets.values, [0, 2, 4])
    }

    func testAServerErrorIsAnError() async {
        var source = SupabaseCatalog(config: Self.config)
        source.transport = { request in
            (Data("{}".utf8), HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!)
        }
        do {
            _ = try await source.fetchBooks()
            XCTFail("expected an error")
        } catch {
            XCTAssertEqual(error as? CatalogFetchError, .http(401))
        }
    }

    func testConfigNeedsBothValuesAndHTTPS() {
        let url = "https://abc.supabase.co", key = "sb_publishable_test"
        XCTAssertEqual(SupabaseConfig(info: ["SupabaseURL": url, "SupabaseKey": key]), Self.config)
        XCTAssertNil(SupabaseConfig(info: nil))
        XCTAssertNil(SupabaseConfig(info: ["SupabaseURL": "", "SupabaseKey": key]), "a blank build setting")
        XCTAssertNil(SupabaseConfig(info: ["SupabaseURL": "$(SUPABASE_URL)", "SupabaseKey": key]), "unexpanded")
        XCTAssertNil(SupabaseConfig(info: ["SupabaseURL": url, "SupabaseKey": " "]))
        XCTAssertNil(SupabaseConfig(info: ["SupabaseURL": "http://abc.supabase.co", "SupabaseKey": key]), "not https")
    }

    func testTheTestBuildHasNoConfigSoShowsTheSample() {
        XCTAssertNil(SupabaseConfig(info: Bundle(for: Catalog.self).infoDictionary))
    }

    // MARK: - The store

    @MainActor
    func testWithNoSourceTheSampleShelfStays() async {
        let store = CatalogStore(source: nil, cacheURL: nil, sample: Self.sample)
        await store.refresh()
        XCTAssertEqual(store.origin, .sample)
        XCTAssertTrue(store.catalog.isSample)
        XCTAssertNil(store.lastError)
    }

    @MainActor
    func testAFetchedCatalogIsShownAndSavedForOffline() async throws {
        let cache = try Self.cacheURL()
        let books = try Catalog.decodeRows(Data(Self.rows.utf8)).books

        let first = CatalogStore(source: FixedSource(result: .success(books)), cacheURL: cache, sample: Self.sample)
        XCTAssertEqual(first.origin, .sample, "nothing saved yet")
        await first.refresh()
        XCTAssertEqual(first.origin, .live)
        XCTAssertFalse(first.catalog.isSample)
        XCTAssertEqual(first.catalog.books.map(\.id), books.map(\.id))

        // Next launch, offline: the saved copy, not the sample.
        let second = CatalogStore(source: FixedSource(result: .failure(URLError(.notConnectedToInternet))),
                                  cacheURL: cache, sample: Self.sample)
        guard case .saved = second.origin else { return XCTFail("expected the saved copy, got \(second.origin)") }
        XCTAssertEqual(second.catalog.books, books)
        await second.refresh()
        XCTAssertEqual(second.catalog.books, books, "a failed refresh leaves the books on screen")
        XCTAssertNotNil(second.lastError)
    }

    @MainActor
    func testAnEmptyCatalogDoesNotEmptyTheVillage() async throws {
        let store = CatalogStore(source: FixedSource(result: .success([])), cacheURL: try Self.cacheURL(),
                                 sample: Self.sample)
        await store.refresh()
        XCTAssertEqual(store.origin, .sample)
        XCTAssertFalse(store.catalog.books.isEmpty)
        XCTAssertNil(store.lastError)
    }

    @MainActor
    func testAnUnreadableSavedCopyFallsBackToTheSample() throws {
        let cache = try Self.cacheURL()
        try Data("not json".utf8).write(to: cache)
        let store = CatalogStore(source: nil, cacheURL: cache, sample: Self.sample)
        XCTAssertEqual(store.origin, .sample)
    }

    func testProfileSaysWhereTheBooksCameFrom() {
        XCTAssertEqual(ProfileView.dataLabel(.sample), "Sample")
        XCTAssertEqual(ProfileView.dataLabel(.live), "Live")
        XCTAssertTrue(ProfileView.dataLabel(.saved(Date())).hasPrefix("Saved "))
    }

    // MARK: - Helpers

    static func sample() -> Catalog { Catalog.sample(bundle: Bundle(for: Catalog.self)) }

    static func cacheURL() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appending(path: "catalog.json")
    }
}

private struct FixedSource: CatalogSource {
    let result: Result<[Book], Error>
    func fetchBooks() async throws -> [Book] { try result.get() }
}

private final class Recorder<T> {
    private let lock = NSLock()
    private var items: [T] = []
    func append(_ item: T) { lock.lock(); items.append(item); lock.unlock() }
    var values: [T] { lock.lock(); defer { lock.unlock() }; return items }
}
