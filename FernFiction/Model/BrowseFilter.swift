import Foundation

/// The approved content-warning vocabulary (REVIEWING.md), grouped as the guide groups it. The catalog sends
/// warnings by name, so names are what Browse filters on. `CatalogTests` checks this list against the migration
/// that seeds the database, so the two can't drift apart.
enum WarningVocabulary {
    static let groups: [(name: String, warnings: [String])] = [
        ("Sexual content", ["Sexual assault", "Dubious consent", "Child sexual abuse", "Incest"]),
        ("Abuse and control", ["Domestic abuse", "Emotional abuse", "Child abuse", "Stalking",
                               "Kidnapping and captivity", "Slavery and trafficking"]),
        ("Self-harm and mental health", ["Suicide", "Suicidal thoughts", "Self-harm", "Eating disorder", "Addiction"]),
        ("Death and loss", ["Death of a child", "Death of a parent", "Animal harm or death", "Pregnancy loss",
                            "Terminal illness"]),
        ("Violence", ["Graphic violence", "Torture", "War", "Body horror"]),
        ("Hate and prejudice", ["Racism", "Homophobia", "Transphobia"]),
        ("Relationships", ["Cheating"]),
    ]

    static var all: [String] { groups.flatMap(\.warnings) }
}

/// How Browse orders what it finds.
enum BrowseSort: String, CaseIterable, Identifiable {
    case title, newest, oldest, mildest, spiciest

    var id: String { rawValue }

    var name: String {
        switch self {
        case .title: "Title"
        case .newest: "Newest first"
        case .oldest: "Oldest first"
        case .mildest: "Mildest first"
        case .spiciest: "Spiciest first"
        }
    }
}

/// What a reader has narrowed Browse to.
///
/// Unknown is never treated as a match: while a spice, warning or audience filter is on, a book that hasn't been
/// reviewed for that part is left out, because "leave out sexual assault" must not let through a book nobody has
/// checked. `showUnreviewed` brings those books back, and Browse marks them as not yet reviewed.
struct BrowseFilter: Equatable {
    /// Cottages to show; empty means every cottage. A book matches if it stands in any of them.
    var cottages: Set<Genre> = []
    /// Spice levels to show; empty (or all five) means any.
    var spice: Set<SpiceLevel> = []
    /// Warning names to leave out: a book with any of them is hidden.
    var leaveOut: Set<String> = []
    var audience: Audience?
    var showUnreviewed = false
    var sort: BrowseSort = .title

    var filtersSpice: Bool { !spice.isEmpty && spice.count < SpiceLevel.allCases.count }
    var filtersWarnings: Bool { !leaveOut.isEmpty }
    /// True when some filter can hide a book because a part of it hasn't been reviewed.
    var needsReviews: Bool { filtersSpice || filtersWarnings || audience != nil }

    /// How many filters are on (sorting isn't one), for the toolbar badge and the summary row.
    var count: Int {
        (cottages.isEmpty ? 0 : 1) + (filtersSpice ? 1 : 0) + (filtersWarnings ? 1 : 0) + (audience == nil ? 0 : 1)
    }

    var isActive: Bool { count > 0 }

    /// The same filter with books not yet reviewed let in: what `showUnreviewed` would list.
    var withUnreviewed: BrowseFilter {
        var wider = self
        wider.showUnreviewed = true
        return wider
    }

    func matches(_ book: Book) -> Bool {
        if !cottages.isEmpty && cottages.isDisjoint(with: book.cottages) { return false }
        if filtersSpice {
            if let level = book.spice { if !spice.contains(level) { return false } }
            else if !showUnreviewed { return false }
        }
        if filtersWarnings {
            if let warnings = book.warnings { if warnings.contains(where: leaveOut.contains) { return false } }
            else if !showUnreviewed { return false }
        }
        if let audience {
            if let theirs = book.audience { if theirs != audience { return false } }
            else if !showUnreviewed { return false }
        }
        return true
    }

    /// Which filtered parts of this book nobody has reviewed yet, for the "not yet reviewed" note on its row.
    func unreviewedParts(of book: Book) -> [String] {
        var parts: [String] = []
        if filtersSpice && book.spice == nil { parts.append("spice") }
        if filtersWarnings && book.warnings == nil { parts.append("warnings") }
        if audience != nil && book.audience == nil { parts.append("audience") }
        return parts
    }

    /// Orders `books`, which arrive in reader (title) order. Books with no year or no spice review go last, in
    /// title order, so an unknown never passes for the newest or the mildest.
    func sorted(_ books: [Book]) -> [Book] {
        func by<K: Comparable>(_ key: (Book) -> K?, descending: Bool) -> [Book] {
            let known = books.compactMap { b in key(b).map { (b, $0) } }
            let order = known.enumerated().sorted { l, r in
                if l.element.1 != r.element.1 { return descending ? l.element.1 > r.element.1 : l.element.1 < r.element.1 }
                return l.offset < r.offset
            }.map(\.element.0)
            return order + books.filter { key($0) == nil }
        }
        switch sort {
        case .title: return books
        case .newest: return by({ $0.year }, descending: true)
        case .oldest: return by({ $0.year }, descending: false)
        case .mildest: return by({ $0.spice?.rawValue }, descending: false)
        case .spiciest: return by({ $0.spice?.rawValue }, descending: true)
        }
    }
}

extension Catalog {
    /// Search, then filter, then sort: what Browse lists.
    func browse(_ query: String, filter: BrowseFilter) -> [Book] {
        filter.sorted(search(query).filter(filter.matches))
    }
}
