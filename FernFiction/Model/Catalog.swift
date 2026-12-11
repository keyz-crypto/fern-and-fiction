import Foundation
import Observation

/// The books the app knows about. Today: a small bundled sample. Phase 3 replaces this with the Supabase catalog.
///
/// A catalog never changes after it loads, so its sorted views are built once here: the village asks every
/// cottage for its books on each redraw, and Browse searches on every keystroke.
@Observable
final class Catalog {
    let books: [Book]
    private(set) var loadError: String?
    let isSample: Bool

    /// Every book in reader order (see `readerOrder`).
    private let byTitle: [Book]
    /// Each genre's books, by title (grouping keeps `byTitle`'s order).
    private let byGenre: [Genre: [Book]]
    /// Title and author with case and accents folded away, in `byTitle`'s order.
    private let searchKeys: [(title: String, author: String)]

    init(books: [Book], isSample: Bool) {
        self.books = books
        self.isSample = isSample
        let sorted = books.sorted(by: Catalog.readerOrder)
        byTitle = sorted
        byGenre = Dictionary(grouping: sorted, by: \.genre)
        searchKeys = sorted.map { (Catalog.searchKey($0.title), Catalog.searchKey($0.author)) }
    }

    /// Reader order for titles: the way Finder sorts names, so case and accents don't split "the" from "The"
    /// and "Book 2" comes before "Book 10". Ties fall back to the catalog id, so the order is total.
    ///
    /// Not `<` on the titles: a property run found that Swift's string comparison sorted a whole catalog and
    /// one genre's share of it in different orders when titles mixed accents, ß and ligatures, so a cottage
    /// could list its books out of order.
    static func readerOrder(_ a: Book, _ b: Book) -> Bool {
        switch a.title.localizedStandardCompare(b.title) {
        case .orderedAscending: return true
        case .orderedDescending: return false
        case .orderedSame: return a.id < b.id
        }
    }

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

    /// Case- and accent-insensitive match on title or author. An empty query returns everything, by title.
    func search(_ query: String) -> [Book] {
        let q = Catalog.searchKey(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !q.isEmpty else { return byTitle }
        var found: [Book] = []
        for (book, key) in zip(byTitle, searchKeys) where key.title.contains(q) || key.author.contains(q) {
            found.append(book)
        }
        return found
    }
}
