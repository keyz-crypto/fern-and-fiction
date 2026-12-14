import Foundation
import Observation

/// The books the app knows about: the Supabase catalog (`catalog_books`, whose rows decode as `Book`) or the
/// bundled sample shelf. `CatalogStore` decides which.
///
/// A catalog never changes after it loads, so its sorted views are built once here: the village asks every
/// cottage for its books on each redraw, and Browse searches on every keystroke.
/// The key books sort by: the folded title, then the exact title, then the id, each compared code point by
/// code point. Comparing plain numbers is a strict total order by construction.
///
/// Property runs found that neither `<` on titles nor `localizedStandardCompare` is consistent on titles that
/// mix accents, ẞ, dotted and dotless i and ligatures: a whole catalog and one genre's share of it came out
/// in different orders, so a cottage could list its books out of order.
struct ReaderSortKey: Comparable {
    private let folded: [UInt32], exact: [UInt32], id: [UInt32]

    init(_ book: Book) {
        func points(_ s: String) -> [UInt32] { s.unicodeScalars.map(\.value) }
        folded = points(Catalog.searchKey(book.title))
        exact = points(book.title)
        id = points(book.id)
    }

    static func < (l: Self, r: Self) -> Bool {
        if l.folded != r.folded { return l.folded.lexicographicallyPrecedes(r.folded) }
        if l.exact != r.exact { return l.exact.lexicographicallyPrecedes(r.exact) }
        return l.id.lexicographicallyPrecedes(r.id)
    }
}

@Observable
final class Catalog {
    let books: [Book]
    private(set) var loadError: String?
    let isSample: Bool

    /// Every book in reader order (see `readerOrder`).
    private let byTitle: [Book]
    /// Each cottage's books, by title: every book on the shelf of each of its `cottages`, once.
    /// Appending in `byTitle`'s order keeps every shelf in reader order.
    private let byGenre: [Genre: [Book]]
    /// Title, author and tag names with case and accents folded away, in `byTitle`'s order.
    private let searchKeys: [(title: String, author: String, tags: [String])]

    init(books: [Book], isSample: Bool) {
        self.books = books
        self.isSample = isSample
        let sorted = books.map { (ReaderSortKey($0), $0) }.sorted { $0.0 < $1.0 }.map(\.1)
        byTitle = sorted
        var shelves: [Genre: [Book]] = [:]
        for book in sorted {
            for genre in book.cottages { shelves[genre, default: []].append(book) }
        }
        byGenre = shelves
        searchKeys = sorted.map { (Catalog.searchKey($0.title), Catalog.searchKey($0.author), $0.tags.map(Catalog.searchKey)) }
    }

    /// Reader order for titles: case and accents folded away, so "the" sits beside "The" and "é" beside "e".
    static func readerOrder(_ a: Book, _ b: Book) -> Bool { ReaderSortKey(a) < ReaderSortKey(b) }

    static func sample(bundle: Bundle = .main) -> Catalog {
        guard let url = bundle.url(forResource: "sample-catalog", withExtension: "json") else {
            let catalog = Catalog(books: [], isSample: true)
            catalog.loadError = "Sample catalog is missing from the app."
            return catalog
        }
        do {
            return Catalog(books: try Catalog.decode(Data(contentsOf: url)), isSample: true)
        } catch {
            let catalog = Catalog(books: [], isSample: true)
            catalog.loadError = "Couldn't read the sample catalog: \(error.localizedDescription)"
            return catalog
        }
    }

    static func decode(_ data: Data) throws -> [Book] {
        try JSONDecoder().decode([Book].self, from: data)
    }

    /// Text folded for matching: case- and accent-insensitive, so "bronte" finds "Brontë". Foundation's
    /// folding leaves ß as it is, so it is spelled out as "ss", the way case-insensitive comparison treats it
    /// (a property run found "ß" no longer matching "ss").
    static func searchKey(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacingOccurrences(of: "ß", with: "ss")
    }

    func books(in genre: Genre) -> [Book] {
        byGenre[genre] ?? []
    }

    /// Case- and accent-insensitive match on title, author or a tag ("enemies to lovers"). An empty query returns
    /// everything, by title.
    func search(_ query: String) -> [Book] {
        let q = Catalog.searchKey(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !q.isEmpty else { return byTitle }
        var found: [Book] = []
        for (book, key) in zip(byTitle, searchKeys) where key.title.contains(q) || key.author.contains(q) || key.tags.contains(where: { $0.contains(q) }) {
            found.append(book)
        }
        return found
    }
}
