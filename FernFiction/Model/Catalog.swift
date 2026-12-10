import Foundation
import Observation

/// The books the app knows about. Today: a small bundled sample. Phase 3 replaces this with the Supabase catalog.
@Observable
final class Catalog {
    private(set) var books: [Book] = []
    private(set) var loadError: String?
    let isSample: Bool

    init(books: [Book], isSample: Bool) {
        self.books = books
        self.isSample = isSample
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

    func books(in genre: Genre) -> [Book] {
        books.filter { $0.genre == genre }.sorted { $0.title < $1.title }
    }

    /// Case- and accent-insensitive match on title or author. An empty query returns everything, by title.
    func search(_ query: String) -> [Book] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let all = books.sorted { $0.title < $1.title }
        guard !q.isEmpty else { return all }
        return all.filter {
            $0.title.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                || $0.author.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
    }
}
