import Foundation

/// A place to read, borrow or buy a book. Every link is a search on the site itself, by ISBN when the book has
/// one, else by title and author: nothing is claimed about stock or price, and none of the links earns us money.
struct BookLink: Identifiable, Equatable {
    enum Kind: String { case library, openLibrary, bookshop }

    let kind: Kind
    let title: String
    let site: String
    let url: URL

    var id: Kind { kind }

    /// SF Symbol for the row.
    var symbol: String {
        switch kind {
        case .library: "building.columns"
        case .openLibrary: "book"
        case .bookshop: "bag"
        }
    }
}

extension Book {
    /// Library first, then reading online, then buying: the order of least to most cost to the reader.
    var links: [BookLink] {
        let byTitle = "\(title) \(author)"
        func url(_ base: String, _ items: [(String, String)]) -> URL {
            var parts = URLComponents(string: base)!
            parts.queryItems = items.map { URLQueryItem(name: $0.0, value: $0.1) }
            return parts.url!
        }
        return [
            BookLink(kind: .library, title: "Find it in a library", site: "WorldCat",
                     url: url("https://search.worldcat.org/search", [("q", isbn13.map { "bn:\($0)" } ?? byTitle)])),
            BookLink(kind: .openLibrary, title: "Borrow or read online", site: "Open Library",
                     url: isbn13.map { URL(string: "https://openlibrary.org/isbn/\($0)")! }
                        ?? url("https://openlibrary.org/search", [("title", title), ("author", author)])),
            BookLink(kind: .bookshop, title: "Buy from an independent bookshop", site: "Bookshop.org",
                     url: url("https://bookshop.org/search", [("keywords", isbn13 ?? byTitle)])),
        ]
    }
}
