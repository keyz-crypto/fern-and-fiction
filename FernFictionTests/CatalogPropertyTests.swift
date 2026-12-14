import XCTest
@testable import FernFiction

/// The catalog as it was first written: filter and sort on every call. Slow but obviously right,
/// so it is the reference the indexed `Catalog` must agree with.
struct ReferenceCatalog {
    let books: [Book]

    func books(in genre: Genre) -> [Book] {
        books.filter { $0.cottages.contains(genre) }.sorted(by: Catalog.readerOrder)
    }

    func search(_ query: String) -> [Book] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = books.sorted(by: Catalog.readerOrder)
        guard !q.isEmpty else { return all }
        return all.filter {
            $0.title.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                || $0.author.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                || $0.tags.contains { $0.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }
}

private func ids(_ books: [Book]) -> [String] { books.map(\.id) }

final class CatalogPropertyTests: XCTestCase {

    // MARK: Honest data (the SpiceLevel.none / Optional mix-up fixed before the first commit)

    /// Unreviewed is never shown as "none", and reviewed is never shown as unreviewed.
    func testUnreviewedAndReviewedLabelsNeverMeet() {
        forAll("spice and warning labels", { rng, size in Gen.book(id: "x", size: size, &rng) }) { book in
            switch book.spice {
            case nil where book.spiceLabel != Book.notReviewed:
                return "unreviewed spice reads \"\(book.spiceLabel)\""
            case let level? where book.spiceLabel != level.name || book.spiceLabel == Book.notReviewed:
                return "reviewed spice \(level) reads \"\(book.spiceLabel)\""
            default: break
            }
            guard let list = book.warnings else {
                return book.warningsLabel == Book.notReviewed ? nil : "unreviewed warnings read \"\(book.warningsLabel)\""
            }
            if list.isEmpty { return book.warningsLabel == "None noted" ? nil : "clear warnings read \"\(book.warningsLabel)\"" }
            return book.warningsLabel == Book.notReviewed ? "reviewed warnings read as unreviewed" : nil
        }
        // And the two states can never share a label.
        XCTAssertFalse(SpiceLevel.allCases.map(\.name).contains(Book.notReviewed))
    }

    /// Saving and loading a book changes nothing; in particular a missing spice level stays missing
    /// instead of turning into "no spice" (rawValue 0).
    func testJSONRoundTripKeepsEveryField() {
        forAll("JSON round trip", { rng, size in Gen.books(size: size, &rng) }) { books in
            guard let data = try? JSONEncoder().encode(books),
                  let back = try? Catalog.decode(data) else { return "could not encode or decode" }
            return back == books ? nil : "decoded books differ from the originals"
        }
    }

    // MARK: Cottages

    /// Every book stands in each of its cottages exactly once and in no other, and each cottage lists its
    /// books by title. With no `alsoIn`, this is the old partition: one cottage per book.
    func testCottagesCoverTheCatalog() {
        forAll("cottage cover", { rng, size in Gen.books(size: size, &rng) }) { books in
            let catalog = Catalog(books: books, isSample: false)
            var seen: [String: Set<Genre>] = [:]
            for genre in Genre.allCases {
                let shelf = catalog.books(in: genre)
                if shelf.contains(where: { !$0.cottages.contains(genre) }) { return "\(genre) shelf holds a book that isn't on its trail" }
                if Set(ids(shelf)).count != shelf.count { return "\(genre) shelf lists a book twice" }
                if zip(shelf, shelf.dropFirst()).contains(where: { Catalog.readerOrder($1, $0) }) { return "\(genre) shelf is out of order" }
                for book in shelf { seen[book.id, default: []].insert(genre) }
            }
            for book in books where seen[book.id] != Set(book.cottages) {
                return "\(book.id) stands in \(seen[book.id] ?? []) but belongs in \(book.cottages)"
            }
            return nil
        }
    }

    /// A book's cottages start with its home genre and never repeat one.
    func testCottagesStartAtHomeAndNeverRepeat() {
        forAll("cottages shape", { rng, size in Gen.book(id: "x", size: size, &rng) }) { book in
            if book.cottages.first != book.genre { return "cottages don't start with the home genre" }
            if Set(book.cottages).count != book.cottages.count { return "cottages repeat a genre" }
            return Set(book.cottages) == Set([book.genre] + book.alsoIn) ? nil : "cottages lost a genre"
        }
    }

    // MARK: Search

    func testSearchReturnsSortedSubsetAndBlankReturnsAll() {
        forAll("search shape", { rng, size in
            (Gen.books(size: size, &rng), Gen.text(maxLength: 4, &rng))
        }) { books, query in
            let catalog = Catalog(books: books, isSample: false)
            let found = catalog.search(query)
            if !Set(ids(found)).isSubset(of: ids(books)) { return "search invented a book" }
            if Set(ids(found)).count != found.count { return "search repeated a book" }
            if zip(found, found.dropFirst()).contains(where: { Catalog.readerOrder($1, $0) }) { return "results out of title order" }
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && found.count != books.count {
                return "a blank query hid books"
            }
            return nil
        }
    }

    /// Any piece of a title or author finds its book, whatever its case or accents.
    func testAnyPieceOfTitleOrAuthorFindsTheBook() {
        forAll("search finds its book", { rng, size in
            let books = Gen.books(size: size, &rng) + [Gen.book(id: "target", size: size, &rng)]
            return (books, Gen.queryFinding(books.last!, &rng))
        }) { books, query in
            Catalog(books: books, isSample: false).search(query).contains { $0.id == "target" }
                ? nil : "query \"\(query)\" missed its book"
        }
    }

    /// Typing more never finds more: if q1 is inside q2, q2's results are a subset of q1's.
    func testLongerQueriesNarrowResults() {
        forAll("search narrows", { rng, size in
            let short = Gen.text(maxLength: 2, &rng)
            return (Gen.books(size: size, &rng), short, Gen.text(maxLength: 2, &rng) + short + Gen.text(maxLength: 2, &rng))
        }) { books, short, long in
            let catalog = Catalog(books: books, isSample: false)
            // A blank short query returns everything, so it trivially holds; skip it to test something.
            if short.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return nil }
            return Set(ids(catalog.search(long))).isSubset(of: ids(catalog.search(short)))
                ? nil : "\"\(long)\" found books that \"\(short)\" did not"
        }
    }

    // MARK: Reader order

    /// Sorting needs a strict weak order, or a whole list and part of it can come out in different orders.
    /// `<` on titles failed this (counterexample 8 in INVARIANTS.md); `readerOrder` must not.
    func testReaderOrderIsAStrictTotalOrder() {
        forAll("reader order is a strict total order", cases: 800, { rng, size in
            let pool = Gen.books(size: size, &rng) + (0..<3).map { Gen.book(id: "extra\($0)", size: size, &rng) }
            return (pool.randomElement(using: &rng)!, pool.randomElement(using: &rng)!, pool.randomElement(using: &rng)!)
        }) { a, b, c in
            let less = Catalog.readerOrder
            if less(a, a) { return "\(a.title) sorts before itself" }
            if less(a, b) && less(b, a) { return "\(a.title) and \(b.title) each sort first" }
            if a.id != b.id && !less(a, b) && !less(b, a) { return "\(a.id) and \(b.id) tie" }
            if less(a, b) && less(b, c) && !less(a, c) { return "\(a.title) < \(b.title) < \(c.title) but not \(a.title) < \(c.title)" }
            return nil
        }
    }

    /// Every shelf comes out in reader order: each cottage, and Browse with an empty search.
    func testShelvesComeOutInReaderOrder() {
        forAll("shelves are sorted", { rng, size in Gen.books(size: size, &rng) }) { books in
            let catalog = Catalog(books: books, isSample: false)
            for shelf in [catalog.search("")] + Genre.allCases.map(catalog.books(in:)) {
                for (x, y) in zip(shelf, shelf.dropFirst()) where Catalog.readerOrder(y, x) {
                    return "\(y.title) is listed after \(x.title)"
                }
            }
            return nil
        }
    }

    // MARK: The fast catalog agrees with the reference

    /// The indexed catalog sorts and shelves exactly like the original code. Its search finds everything the
    /// original found, plus matches inside letters that fold to several letters (ﬁ → fi, ß → ss), which the
    /// original missed: a property run found "i" inside "ﬁ". The original also matches half of an expanded
    /// letter (capital ẞ against a single "s"); the indexed search needs the whole "ss", so those books may
    /// drop out, but only when the query holds such a letter. Tags are searched the same way. Any other difference
    /// fails.
    func testIndexedCatalogMatchesReference() {
        forAll("indexed equals reference", cases: 1500, { rng, size in
            let books = Gen.books(size: size, &rng)
            let query = Gen.bool(&rng) && !books.isEmpty
                ? Gen.queryFinding(books.randomElement(using: &rng)!, &rng)
                : Gen.text(maxLength: 4, &rng)
            return (books, query)
        }) { books, query in
            let fast = Catalog(books: books, isSample: false), slow = ReferenceCatalog(books: books)
            for genre in Genre.allCases where ids(fast.books(in: genre)) != ids(slow.books(in: genre)) {
                return "books(in: \(genre)) differs: \(ids(fast.books(in: genre))) vs \(ids(slow.books(in: genre)))"
            }
            let a = fast.search(query), b = slow.search(query)
            let expands = { (s: String) in s.contains { Catalog.searchKey(String($0)).count > 1 } }
            let lost = b.filter { !ids(a).contains($0.id) }
            if !lost.isEmpty && !expands(query) {
                return "search(\"\(query)\") lost books: indexed \(ids(a)), reference \(ids(b))"
            }
            let kept = Set(ids(a))
            if ids(a.filter { Set(ids(b)).contains($0.id) }) != ids(b.filter { kept.contains($0.id) }) {
                return "search(\"\(query)\") reordered results"
            }
            // Tags fold like titles and authors (a property run found "ÉS" inside the tag "ëẞü": ẞ → ss).
            if let extra = a.first(where: {
                !ids(b).contains($0.id) && !expands($0.title) && !expands($0.author) && !$0.tags.contains(where: expands)
            }) {
                return "search(\"\(query)\") found \(extra.id) with no folding to explain it"
            }
            return nil
        }
    }

    // MARK: The bundled sample

    func testSampleDataIsWellFormed() {
        let catalog = Catalog.sample(bundle: Bundle(for: Catalog.self))
        let thisYear = Calendar.current.component(.year, from: Date())
        for book in catalog.books {
            XCTAssertEqual(book.title, book.title.trimmingCharacters(in: .whitespacesAndNewlines), book.id)
            XCTAssertFalse(book.title.isEmpty || book.author.isEmpty, book.id)
            if let year = book.year { XCTAssertTrue((1...thisYear).contains(year), "\(book.id) year \(year)") }
            XCTAssertFalse(book.alsoIn.contains(book.genre), "\(book.id) lists its home cottage again")
            XCTAssertEqual(Set(book.alsoIn).count, book.alsoIn.count, "\(book.id) repeats a cottage")
            if let isbn = book.isbn13 { XCTAssertTrue(isValidISBN13(isbn), "\(book.id) ISBN \(isbn)") }
        }
    }
}

/// ISBN-13 check digit: weights 1,3,1,3,... over all 13 digits sum to a multiple of 10.
func isValidISBN13(_ s: String) -> Bool {
    let digits = s.compactMap(\.wholeNumberValue)
    guard digits.count == 13, s.count == 13 else { return false }
    return digits.enumerated().reduce(0) { $0 + $1.element * ($1.offset.isMultiple(of: 2) ? 1 : 3) } % 10 == 0
}
