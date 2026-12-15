import Foundation

/// A top-level genre. Each one is a cottage in the village.
///
/// Young Adult is not here: it is an age group, not a genre, so it is `Audience`. A YA fantasy stands in the
/// Fantasy cottage instead of having to choose between two.
enum Genre: String, Codable, CaseIterable, Identifiable {
    case romance, romantasy, fantasy, mystery, sciFi, literary, horror, historical

    var id: String { rawValue }

    var name: String {
        switch self {
        case .romance: "Romance"
        case .romantasy: "Romantasy"
        case .fantasy: "Fantasy"
        case .mystery: "Mystery & Thriller"
        case .sciFi: "Science Fiction"
        case .literary: "Literary"
        case .horror: "Horror"
        case .historical: "Historical"
        }
    }
}

/// Who a book is written for. `nil` on a book means nobody has checked yet.
enum Audience: String, Codable, CaseIterable {
    case adult
    case youngAdult = "young_adult"

    var name: String {
        switch self {
        case .adult: "Adult"
        case .youngAdult: "Young adult"
        }
    }
}

/// How steamy a book is. `nil` on a book means nobody has reviewed it yet, which is never the same as `.noSpice`.
enum SpiceLevel: Int, Codable, CaseIterable {
    case noSpice = 0, mild, moderate, high, explicit

    var name: String {
        switch self {
        case .noSpice: "No spice"
        case .mild: "Mild"
        case .moderate: "Moderate"
        case .high: "High"
        case .explicit: "Explicit"
        }
    }

    /// What this level means on the page, for readers (the reviewers' scale is in REVIEWING.md).
    var meaning: String {
        switch self {
        case .noSpice: "No sexual content. Affection at most."
        case .mild: "Kissing on the page. Anything more happens off it."
        case .moderate: "Sexual tension and some lead-up, then the scene fades out."
        case .high: "One or two on-page sex scenes, not graphic."
        case .explicit: "Several on-page sex scenes, or graphic detail."
        }
    }
}

struct Book: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let author: String
    /// First publication year. `nil` when no provider gives one; never guessed.
    let year: Int?
    /// The book's home cottage: its trail sign and blaze.
    let genre: Genre
    /// Other cottages the book also stands in (Fourth Wing: Romantasy, also Fantasy). `cottages` drops any repeat.
    let alsoIn: [Genre]
    /// `nil` until checked.
    let audience: Audience?
    /// Only set from a provider record; never typed in by hand.
    let isbn13: String?
    /// `nil` until an admin has reviewed it.
    let spice: SpiceLevel?
    /// `nil` until reviewed. An empty array means reviewed and nothing to warn about.
    let warnings: [String]?
    /// Open Library cover id. `nil` when no cover is known; the app then shows the book's trail blaze.
    var coverID: Int? = nil
    /// The provider's description, as given. `nil` when there is none.
    var about: String? = nil
    /// Sub-genre, mood and trope names. Search matches them, like the server's `search_books`.
    var tags: [String] = []
    /// Where `about` came from: "open_library" or "google_books". `nil` on older copies, which only had Open Library's.
    var descriptionSource: String? = nil
    /// Google Books' cover, sent only when no edition has an Open Library cover.
    var googleCoverURL: String? = nil
    /// The shown edition's page count, for the quiz's length question. `nil` when no provider gives one.
    var pageCount: Int? = nil

    enum CodingKeys: String, CodingKey {
        case id, title, author, year, genre, isbn13, spice, warnings, tags
        case alsoIn = "also_in"
        case audience
        case coverID = "cover_id"
        case about = "description"
        case descriptionSource = "description_source"
        case googleCoverURL = "google_cover_url"
        case pageCount = "page_count"
    }

    /// The cover image: Open Library's (medium, about 180 points wide), else Google Books', else none. Google's is
    /// used only as an https books.google.com address, whatever the server sends.
    var coverURL: URL? {
        if let coverID { return URL(string: "https://covers.openlibrary.org/b/id/\(coverID)-M.jpg")! }
        guard let googleCoverURL, let url = URL(string: googleCoverURL), url.scheme == "https",
              url.host() == "books.google.com" else { return nil }
        return url
    }

    /// The site to credit under the description.
    var descriptionCredit: String {
        descriptionSource == "google_books" ? "Description from Google Books" : "Description from Open Library"
    }

    static let notReviewed = "Not yet reviewed"

    /// Every cottage the book stands in, home first, each once.
    var cottages: [Genre] {
        var seen: Set<Genre> = [genre]
        return [genre] + alsoIn.filter { seen.insert($0).inserted }
    }

    var spiceLabel: String { spice?.name ?? Book.notReviewed }

    var warningsLabel: String {
        guard let warnings else { return Book.notReviewed }
        return warnings.isEmpty ? "None noted" : warnings.joined(separator: ", ")
    }

    var audienceLabel: String { audience?.name ?? Book.notReviewed }
}

extension Book {
    /// `also_in`, `audience`, `cover_id`, `description`, `tags`, `description_source`, `google_cover_url` and `page_count` may be
    /// missing in older JSON (the bundled sample,
    /// a copy saved by an earlier version): no other cottages, audience unknown, no cover, no description, no tags.
    /// A cottage in `also_in` that this version of the app doesn't know is left out, not an error: the book still
    /// stands in its home cottage.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(String.self, forKey: .id),
                  title: try c.decode(String.self, forKey: .title),
                  author: try c.decode(String.self, forKey: .author),
                  year: try c.decodeIfPresent(Int.self, forKey: .year),
                  genre: try c.decode(Genre.self, forKey: .genre),
                  alsoIn: (try c.decodeIfPresent([String].self, forKey: .alsoIn) ?? []).compactMap(Genre.init(rawValue:)),
                  audience: try c.decodeIfPresent(Audience.self, forKey: .audience),
                  isbn13: try c.decodeIfPresent(String.self, forKey: .isbn13),
                  spice: try c.decodeIfPresent(SpiceLevel.self, forKey: .spice),
                  warnings: try c.decodeIfPresent([String].self, forKey: .warnings),
                  coverID: try c.decodeIfPresent(Int.self, forKey: .coverID),
                  about: try c.decodeIfPresent(String.self, forKey: .about),
                  tags: try c.decodeIfPresent([String].self, forKey: .tags) ?? [],
                  descriptionSource: try c.decodeIfPresent(String.self, forKey: .descriptionSource),
                  googleCoverURL: try c.decodeIfPresent(String.self, forKey: .googleCoverURL),
                  pageCount: try c.decodeIfPresent(Int.self, forKey: .pageCount))
    }
}
