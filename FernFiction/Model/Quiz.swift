import Foundation

// The quiz (QUIZ.md, approved 15 Dec 2026): seven skippable questions, then up to five books per chosen cottage,
// each with the reasons it was picked. Pure logic, no UI, so every rule is unit-tested in `QuizTests`.

/// How long a reader wants the book to be (question 5). A preference: it reorders, never removes.
enum QuizLength: String, Codable, CaseIterable, Identifiable {
    case short, medium, long

    var id: String { rawValue }

    var name: String {
        switch self {
        case .short: "Short"
        case .medium: "Medium"
        case .long: "Long"
        }
    }

    var range: String {
        switch self {
        case .short: "Under 300 pages"
        case .medium: "300 to 450 pages"
        case .long: "Over 450 pages"
        }
    }

    /// "a short one", for the why line.
    var described: String { "a \(name.lowercased()) one" }

    static func of(pages: Int) -> QuizLength {
        pages < 300 ? .short : pages <= 450 ? .medium : .long
    }
}

/// Older or newer (question 6), by first-publication year. A preference.
enum QuizEra: String, Codable, CaseIterable, Identifiable {
    case classic, modern, recent

    var id: String { rawValue }

    var name: String {
        switch self {
        case .classic: "Classics"
        case .modern: "Modern"
        case .recent: "Recent"
        }
    }

    var range: String {
        switch self {
        case .classic: "First published before 1960"
        case .modern: "1960 to 2009"
        case .recent: "2010 on"
        }
    }

    var described: String {
        switch self {
        case .classic: "a classic"
        case .modern: "a modern one"
        case .recent: "a recent one"
        }
    }

    static func of(year: Int) -> QuizEra {
        year < 1960 ? .classic : year < 2010 ? .modern : .recent
    }
}

/// A reader's answers. Every question can be skipped: `nil` or empty means "any".
struct QuizAnswers: Codable, Equatable {
    /// Question 1. Empty means "Surprise me": every cottage.
    var cottages: Set<Genre> = []
    /// Question 2: the most spice the reader wants. `nil` means any.
    var spiceCeiling: SpiceLevel?
    /// Question 3: warning names to avoid.
    var avoid: Set<String> = []
    /// Question 4. `nil` means either.
    var audience: Audience?
    /// Question 5.
    var length: QuizLength?
    /// Question 6.
    var era: QuizEra?
    /// Question 7: the id of a book the reader loved.
    var lovedBookID: String?
    /// Fixes the order among equal picks for this run, so reopening the results doesn't reshuffle them.
    var seed: UInt64 = 0

    /// These answers with the run's shuffle cleared, to compare what the reader chose.
    var withoutSeed: QuizAnswers {
        var copy = self
        copy.seed = 0
        return copy
    }

    /// The cottages that get a section, in village order.
    var sections: [Genre] { cottages.isEmpty ? Genre.allCases : Genre.allCases.filter(cottages.contains) }

    /// The must-match answers as a Browse filter, so the quiz and Browse treat unreviewed books the same way.
    func filter(showUnreviewed: Bool) -> BrowseFilter {
        BrowseFilter(cottages: cottages,
                     spice: spiceCeiling.map { c in Set(SpiceLevel.allCases.filter { $0.rawValue <= c.rawValue }) } ?? [],
                     leaveOut: avoid,
                     audience: audience,
                     showUnreviewed: showUnreviewed)
    }
}

/// One reason a book was picked: a fact from its page and how it meets an answer. Must-match facts earn no
/// points (every pick meets them); preferences earn the points in QUIZ.md section 4. A pick's score is the sum of
/// its reasons' points, so the "why" can always be read straight off the score.
struct QuizReason: Equatable {
    let text: String
    var points = 0
    /// False for a plain fact that doesn't meet an answer (a mismatch, or something unknown or unreviewed), so it
    /// is never shown with a tick.
    var fits = true
}

struct QuizPick: Identifiable, Equatable {
    let book: Book
    let reasons: [QuizReason]
    /// Parts an answer asked about that nobody has reviewed yet; only when the reader asked to see those books.
    let unreviewed: [String]

    var id: String { book.id }
    var score: Int { reasons.reduce(0) { $0 + $1.points } }
}

struct QuizSection: Identifiable, Equatable {
    let genre: Genre
    let picks: [QuizPick]
    /// Books in this cottage that might fit but aren't reviewed for an answer yet (and so are left out).
    let heldBack: Int
    /// Which review is most often missing among those ("spice", "warnings" or "audience").
    let heldBackFor: String?
    /// Every book in this cottage that fits the answers, shown or not.
    var fitCount = 0
    /// When the last places go to books that fit exactly as well as others not shown: how many fit that well, and
    /// how many of the shown picks were drawn from them. `nil` when the picks aren't a draw.
    var draw: (from: Int, shown: Int)? = nil

    var id: String { genre.rawValue }

    static func == (l: Self, r: Self) -> Bool {
        l.genre == r.genre && l.picks == r.picks && l.heldBack == r.heldBack && l.heldBackFor == r.heldBackFor
            && l.fitCount == r.fitCount && l.draw?.from == r.draw?.from && l.draw?.shown == r.draw?.shown
    }

    /// Said under the picks when some of them are a random draw among equals, so a draw never reads as a ranking.
    var drawNote: String? {
        guard let draw else { return nil }
        if draw.shown == picks.count {
            return "\(draw.from) \(genre.name) books fit your answers equally well. These \(draw.shown) are a random handful of them."
        }
        return "\(fitCount) \(genre.name) books fit. The last \(draw.shown) shown are a random handful of the \(draw.from) that fit equally well."
    }

    /// Said under a section with fewer than five picks: how many fit and what's holding the rest back.
    var shortfall: String? {
        guard picks.count < Quiz.perCottage else { return nil }
        let fit = switch picks.count {
        case 0: "No \(genre.name) books fit your answers."
        case 1: "Only 1 \(genre.name) book fits."
        default: "Only \(picks.count) \(genre.name) books fit."
        }
        guard heldBack > 0, let heldBackFor else { return fit }
        return fit + (heldBack == 1 ? " 1 more isn't reviewed for \(heldBackFor) yet."
                                    : " \(heldBack) more aren't reviewed for \(heldBackFor) yet.")
    }
}

struct QuizResults: Equatable {
    let sections: [QuizSection]
    /// Books left out only because a review is missing, across every section.
    var heldBack: Int { sections.reduce(0) { $0 + $1.heldBack } }
    var isEmpty: Bool { sections.allSatisfy(\.picks.isEmpty) }
}

enum Quiz {
    static let perCottage = 5

    /// Points for each preference (QUIZ.md section 4).
    enum Points {
        static let homeCottage = 2, alsoInCottage = 1
        static let length = 2, era = 1
        static let sameAuthor = 3, sharesCottage = 2, similarSpice = 1
    }

    /// The picks for `answers` from `books`. `showUnreviewed` brings back books left out only because a review an
    /// answer needs is missing; those come marked. `pages` turns a cottage's draw to its next handful ("Show 5
    /// others"), going round to the first again after the last.
    static func picks(from books: [Book], answers: QuizAnswers, showUnreviewed: Bool = false,
                      pages: [Genre: Int] = [:]) -> QuizResults {
        let loved = answers.lovedBookID.flatMap { id in books.first { $0.id == id } }
        let strict = answers.filter(showUnreviewed: false)
        let wide = answers.filter(showUnreviewed: true)
        let shown = showUnreviewed ? wide : strict
        let sections = answers.sections

        var picksBy: [Genre: [(pick: QuizPick, reviewed: Bool, shuffle: UInt64)]] = [:]
        var heldBy: [Genre: [String]] = [:]
        var heldCount: [Genre: Int] = [:]
        for book in books where book.id != loved?.id {
            // One section per book: its home cottage if chosen, else the first chosen cottage it also stands in.
            guard let section = book.cottages.first(where: sections.contains) else { continue }
            if shown.matches(book) {
                let pick = QuizPick(book: book, reasons: reasons(for: book, answers: answers, loved: loved),
                                    unreviewed: shown.unreviewedParts(of: book))
                let reviewed = book.spice != nil && book.warnings != nil && book.audience != nil
                picksBy[section, default: []].append((pick, reviewed, shuffleKey(book.id, seed: answers.seed)))
            } else if wide.matches(book) {
                heldBy[section, default: []].append(contentsOf: strict.unreviewedParts(of: book))
                heldCount[section, default: 0] += 1
            }
        }

        return QuizResults(sections: sections.map { genre in
            let ordered = (picksBy[genre] ?? []).sorted { l, r in
                if l.pick.score != r.pick.score { return l.pick.score > r.pick.score }
                if l.reviewed != r.reviewed { return l.reviewed }
                if l.shuffle != r.shuffle { return l.shuffle < r.shuffle }
                return l.pick.book.id < r.pick.book.id
            }
            let parts = heldBy[genre] ?? []
            let counts = Dictionary(parts.map { ($0, 1) }, uniquingKeysWith: +)
            let mostMissing = ["spice", "warnings", "audience"].max { counts[$0, default: 0] < counts[$1, default: 0] }
            let held = heldCount[genre] ?? 0
            // Books tied with the last place (same score, same review state) share the remaining places by lot.
            var shown = Array(ordered.prefix(perCottage))
            var draw: (from: Int, shown: Int)?
            if ordered.count > perCottage, let last = shown.last {
                let tied = ordered.filter { $0.pick.score == last.pick.score && $0.reviewed == last.reviewed }
                let fixed = shown.filter { !($0.pick.score == last.pick.score && $0.reviewed == last.reviewed) }
                let slots = perCottage - fixed.count
                if tied.count > slots {
                    let start = ((pages[genre] ?? 0) * slots) % tied.count
                    shown = fixed + (0..<slots).map { tied[(start + $0) % tied.count] }
                    draw = (tied.count, slots)
                }
            }
            return QuizSection(genre: genre, picks: shown.map(\.pick),
                               heldBack: held, heldBackFor: held > 0 ? mostMissing : nil,
                               fitCount: ordered.count, draw: draw)
        })
    }

    /// Why `book` fits, in the reader's words, from facts on its page only. A missing fact says so.
    static func reasons(for book: Book, answers: QuizAnswers, loved: Book?) -> [QuizReason] {
        var out: [QuizReason] = []
        let chosen = answers.cottages
        if chosen.isEmpty {
            out.append(QuizReason(text: book.genre.name, points: Points.homeCottage))
        } else if chosen.contains(book.genre) {
            out.append(QuizReason(text: "\(book.genre.name) (you chose it)", points: Points.homeCottage))
        } else if let also = book.alsoIn.first(where: chosen.contains) {
            out.append(QuizReason(text: "Also stands in \(also.name) (you chose it)", points: Points.alsoInCottage))
        }

        if let ceiling = answers.spiceCeiling, ceiling != .explicit {
            let asked = ceiling == .noSpice ? "you asked for none" : "you said up to \(ceiling.name.lowercased())"
            out.append(QuizReason(text: book.spice.map { "Spice: \($0.name) (\(asked))" } ?? "Spice not yet reviewed", fits: book.spice != nil))
        }
        if !answers.avoid.isEmpty {
            out.append(QuizReason(text: book.warnings == nil ? "Warnings not yet reviewed" : "None of the warnings you avoid",
                                  fits: book.warnings != nil))
        }
        if let audience = answers.audience {
            out.append(QuizReason(text: book.audience == nil ? "Audience not yet reviewed"
                                                             : "Written for \(audience == .adult ? "adults" : "young adults") (as you asked)",
                                  fits: book.audience != nil))
        }

        if let length = answers.length {
            if let pages = book.pageCount {
                let match = QuizLength.of(pages: pages) == length
                out.append(QuizReason(text: match ? "\(pages) pages, \(length.described)" : "\(pages) pages",
                                      points: match ? Points.length : 0, fits: match))
            } else {
                out.append(QuizReason(text: "Length unknown", fits: false))
            }
        }
        if let era = answers.era {
            if let year = book.year {
                let match = QuizEra.of(year: year) == era
                out.append(QuizReason(text: match ? "First published \(year), \(era.described)" : "First published \(year)",
                                      points: match ? Points.era : 0, fits: match))
            } else {
                out.append(QuizReason(text: "Year first published unknown", fits: false))
            }
        }

        if let loved {
            var likeness: [String] = []
            var points = 0
            if sameAuthor(book, loved) { likeness.append("same author"); points += Points.sameAuthor }
            let shared = book.cottages.filter(loved.cottages.contains)
            if !shared.isEmpty {
                likeness.append("also " + shared.map(\.name).joined(separator: " and "))
                points += Points.sharesCottage
            }
            if let a = book.spice, let b = loved.spice, abs(a.rawValue - b.rawValue) <= 1 {
                likeness.append("similar spice")
                points += Points.similarSpice
            }
            if !likeness.isEmpty {
                out.append(QuizReason(text: "Like \(loved.title): " + likeness.joined(separator: ", "), points: points))
            }
        }
        return out
    }

    /// Two books share an author if any credited name matches (the catalog joins several with ", ").
    static func sameAuthor(_ a: Book, _ b: Book) -> Bool {
        func names(_ book: Book) -> Set<String> {
            Set(book.author.split(separator: ",").map { Catalog.searchKey($0.trimmingCharacters(in: .whitespaces)) })
        }
        return !names(a).isDisjoint(with: names(b))
    }

    /// A stable shuffle position for a book in one run: FNV-1a over the id, mixed with the run's seed. Swift's
    /// `Hasher` is reseeded on every launch, so it can't keep a run's order across reopenings.
    static func shuffleKey(_ id: String, seed: UInt64) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325 ^ seed
        for byte in id.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        // A final mix so nearby seeds give unrelated orders.
        hash ^= hash >> 33
        hash = hash &* 0xff51_afd7_ed55_8ccd
        hash ^= hash >> 33
        return hash
    }
}

/// What the quiz remembers: the last answers, on this phone only (UserDefaults), never sent anywhere. The reader
/// can turn remembering off, which also forgets.
struct QuizMemory {
    static let answersKey = "quizAnswers"
    static let rememberKey = "quizRemember"
    static let rememberWarningsKey = "quizRememberWarnings"

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var remembers: Bool {
        get { defaults.object(forKey: Self.rememberKey) as? Bool ?? true }
        nonmutating set {
            defaults.set(newValue, forKey: Self.rememberKey)
            if !newValue { forget() }
        }
    }

    /// Warnings to avoid can reveal what a reader has lived through, so they're kept only when the reader asks, even
    /// while other answers are remembered. Off until turned on.
    var remembersWarnings: Bool {
        get { defaults.bool(forKey: Self.rememberWarningsKey) }
        nonmutating set {
            defaults.set(newValue, forKey: Self.rememberWarningsKey)
            if !newValue, var saved = load(), !saved.avoid.isEmpty {
                saved.avoid = []
                save(saved)
            }
        }
    }

    var hasAnswers: Bool { defaults.data(forKey: Self.answersKey) != nil }

    func load() -> QuizAnswers? {
        guard remembers, let data = defaults.data(forKey: Self.answersKey) else { return nil }
        return try? JSONDecoder().decode(QuizAnswers.self, from: data)
    }

    func save(_ answers: QuizAnswers) {
        var answers = answers
        if !remembersWarnings { answers.avoid = [] }
        guard remembers, let data = try? JSONEncoder().encode(answers) else { return }
        defaults.set(data, forKey: Self.answersKey)
    }

    func forget() { defaults.removeObject(forKey: Self.answersKey) }
}
