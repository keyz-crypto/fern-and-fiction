import Foundation
import Observation

/// Where the Supabase catalog lives. Read from Info.plist (`SupabaseURL`, `SupabaseKey`), which the build fills
/// from the `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` build settings. The key is the project's publishable
/// (anon) key: it only lets guests read what row-level security already allows, so it may ship in the app.
struct SupabaseConfig: Equatable {
    let url: URL
    let key: String

    init(url: URL, key: String) {
        self.url = url
        self.key = key
    }

    /// `nil` unless both values are set (a blank or unexpanded `$(…)` build setting counts as unset) and the URL is
    /// https. With no config the app shows the bundled sample shelf.
    init?(info: [String: Any]?) {
        func value(_ name: String) -> String? {
            guard let s = (info?[name] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !s.isEmpty, !s.contains("$(") else { return nil }
            return s
        }
        guard let urlText = value("SupabaseURL"), let key = value("SupabaseKey"),
              let url = URL(string: urlText), url.scheme == "https", url.host() != nil else { return nil }
        self.init(url: url, key: key)
    }
}

/// Somewhere the whole catalog can be fetched from.
protocol CatalogSource {
    func fetchBooks() async throws -> [Book]
}

enum CatalogFetchError: Error, LocalizedError, Equatable {
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .http(let status): "The catalog server answered with HTTP \(status)."
        }
    }
}

/// Reads `catalog_books` through Supabase's REST API, a page at a time, as a guest.
struct SupabaseCatalog: CatalogSource {
    let config: SupabaseConfig
    var pageSize = 1000
    var transport: (URLRequest) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(for: $0) }

    /// The `Book` fields, in the view's column names.
    static let columns = "id,title,author,year,genre,also_in,audience,isbn13,spice,warnings,cover_id,description,tags,description_source,google_cover_url,page_count"

    func request(offset: Int) -> URLRequest {
        var parts = URLComponents(url: config.url.appending(path: "rest/v1/catalog_books"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [
            URLQueryItem(name: "select", value: Self.columns),
            // A stable order, so pages neither skip nor repeat a book.
            URLQueryItem(name: "order", value: "id.asc"),
            URLQueryItem(name: "limit", value: String(pageSize)),
            URLQueryItem(name: "offset", value: String(offset)),
        ]
        var request = URLRequest(url: parts.url!, timeoutInterval: 20)
        // The publishable key goes in `apikey` only; with no Authorization header the request reads as a guest.
        request.setValue(config.key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    func fetchBooks() async throws -> [Book] {
        var books: [Book] = []
        var offset = 0
        while true {
            let (data, response) = try await transport(request(offset: offset))
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else { throw CatalogFetchError.http(status) }
            let page = try Catalog.decodeRows(data)
            books += page.books
            guard page.rows == pageSize else { return books }
            offset += pageSize
        }
    }
}

extension Catalog {
    /// Rows from the server, one book each. A row this version of the app can't read (a cottage or audience it
    /// doesn't know yet) is skipped rather than failing the whole catalog. `rows` counts every row, read or not.
    static func decodeRows(_ data: Data) throws -> (books: [Book], rows: Int) {
        struct Row: Decodable {
            let book: Book?
            init(from decoder: Decoder) throws { book = try? Book(from: decoder) }
        }
        let rows = try JSONDecoder().decode([Row].self, from: data)
        return (rows.compactMap(\.book), rows.count)
    }
}

/// The catalog the app shows, and where it came from.
///
/// Launch shows the last catalog saved on the device, or the bundled sample if there is none, then asks Supabase
/// for the current one. A catalog that arrives replaces what is shown and is saved for next time; a failed or empty
/// fetch leaves what is shown alone, so readers offline still have their books.
@MainActor
@Observable
final class CatalogStore {
    enum Origin: Equatable {
        /// The bundled sample shelf.
        case sample
        /// The copy saved on the device at this time.
        case saved(Date)
        /// Fetched from Supabase since launch.
        case live
    }

    private(set) var catalog: Catalog
    private(set) var origin: Origin
    /// Why the last refresh failed; `nil` after a successful one.
    private(set) var lastError: String?

    private let source: CatalogSource?
    private let cacheURL: URL?

    init(source: CatalogSource?, cacheURL: URL?, sample: () -> Catalog) {
        self.source = source
        self.cacheURL = cacheURL
        if let cacheURL, let saved = Self.readSaved(from: cacheURL), !saved.books.isEmpty {
            catalog = Catalog(books: saved.books, isSample: false)
            origin = .saved(saved.savedAt)
        } else {
            catalog = sample()
            origin = .sample
        }
    }

    /// The app's store. Without a Supabase config, or with `-catalog sample` (screenshots and UI checks), it is the
    /// sample shelf alone: nothing is fetched and no saved copy is read.
    static func forApp(bundle: Bundle = .main, defaults: UserDefaults = .standard) -> CatalogStore {
        let config = defaults.string(forKey: "catalog") == "sample" ? nil : SupabaseConfig(info: bundle.infoDictionary)
        guard let config else { return CatalogStore(source: nil, cacheURL: nil, sample: { Catalog.sample(bundle: bundle) }) }
        let cacheURL = URL.applicationSupportDirectory.appending(path: "catalog.json")
        return CatalogStore(source: SupabaseCatalog(config: config), cacheURL: cacheURL,
                            sample: { Catalog.sample(bundle: bundle) })
    }

    /// Whether there is a server to refresh from (false for the sample-only builds).
    var canRefresh: Bool { source != nil }

    /// A quiet line for Browse when the last refresh failed: what is on screen instead. `nil` when all is well.
    var notice: String? {
        guard lastError != nil else { return nil }
        switch origin {
        case .live: return nil
        case .saved(let date):
            return "Couldn't update the catalog. Showing the copy saved " +
                date.formatted(date: .abbreviated, time: .omitted) + "."
        case .sample: return "Couldn't reach the catalog. Showing the sample shelf."
        }
    }

    func refresh() async {
        guard let source else { return }
        do {
            let books = try await source.fetchBooks()
            lastError = nil
            // Nothing imported yet: keep the shelf we have rather than show an empty village.
            guard !books.isEmpty else { return }
            catalog = Catalog(books: books, isSample: false)
            origin = .live
            if let cacheURL { try? Self.save(books, to: cacheURL) }
        } catch {
            lastError = error.localizedDescription
        }
    }

    private struct Saved: Codable {
        let savedAt: Date
        let books: [Book]
    }

    private static func readSaved(from url: URL) -> Saved? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Saved.self, from: data)
    }

    private static func save(_ books: [Book], to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(Saved(savedAt: Date(), books: books)).write(to: url, options: .atomic)
    }
}
