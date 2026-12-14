import XCTest
@testable import FernFiction

// A small property-testing kit with no dependencies: a seeded generator, many random cases per property,
// and a failure message that names the seed, so any failure replays exactly with PROPERTY_SEED=<seed>.

/// SplitMix64: tiny, fast, and good enough to drive test-case generation.
struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum Property {
    /// Fixed by PROPERTY_SEED to replay a failure; otherwise fresh each run, so CI keeps exploring new cases.
    static let seed: UInt64 = ProcessInfo.processInfo.environment["PROPERTY_SEED"].flatMap(UInt64.init)
        ?? UInt64.random(in: 1...UInt64.max)
}

/// Checks `property` against `cases` generated values. `property` returns nil when it holds, or a description
/// of what went wrong. Values start small and grow (`size` runs 0 to 30), so early failures are easy to read.
func forAll<T>(_ name: String, cases: Int = 400,
               file: StaticString = #filePath, line: UInt = #line,
               _ generate: (inout SeededRandom, Int) -> T,
               _ property: (T) -> String?) {
    // Mix in the property's name with a stable hash (String.hashValue changes every launch, which breaks replay).
    let nameHash = name.utf8.reduce(UInt64(5381)) { ($0 &<< 5) &+ $0 &+ UInt64($1) }
    var rng = SeededRandom(seed: Property.seed ^ nameHash)
    for n in 0..<cases {
        let value = generate(&rng, min(n / 10, 30))
        if let problem = property(value) {
            XCTFail("\(name): failed on case \(n). Replay with PROPERTY_SEED=\(Property.seed).\n\(problem)\nCounterexample: \(value)",
                    file: file, line: line)
            return
        }
    }
}

// MARK: Generators

enum Gen {
    /// Letters chosen to stress case and accent folding: precomposed and combining accents, ß and ẞ,
    /// dotless and dotted i, a ligature, Ø, apostrophes, ampersands and spaces.
    static let trickyLetters: [String] = [
        "a", "b", "e", "i", "n", "o", "s", "u", "A", "E", "I", "N", "O", "S",
        "é", "É", "è", "ë", "ü", "Ü", "ñ", "Ñ", "ç", "ø", "Ø", "ß", "ẞ", "ı", "İ", "ﬁ",
        "e\u{301}", "u\u{308}", " ", " ", "'", "&", "-",
    ]

    static func int(_ range: ClosedRange<Int>, _ rng: inout SeededRandom) -> Int { Int.random(in: range, using: &rng) }

    static func bool(_ rng: inout SeededRandom) -> Bool { Bool.random(using: &rng) }

    static func text(maxLength: Int, _ rng: inout SeededRandom) -> String {
        let n = int(0...max(0, maxLength), &rng)
        return (0..<n).map { _ in trickyLetters.randomElement(using: &rng)! }.joined()
    }

    static func nonEmptyText(maxLength: Int, _ rng: inout SeededRandom) -> String {
        let t = text(maxLength: maxLength, &rng)
        return t.trimmingCharacters(in: .whitespaces).isEmpty ? "a" + t : t
    }

    static func book(id: String, size: Int, titles: [String] = [], _ rng: inout SeededRandom) -> Book {
        // Reuse an earlier title now and then, so equal titles (and the order of ties) get exercised.
        let title = !titles.isEmpty && int(0...4, &rng) == 0
            ? titles.randomElement(using: &rng)!
            : nonEmptyText(maxLength: 2 + size, &rng)
        let spice: SpiceLevel? = bool(&rng) ? nil : SpiceLevel.allCases.randomElement(using: &rng)
        let warnings: [String]? = switch int(0...2, &rng) {
        case 0: nil
        case 1: []
        default: (0..<int(1...3, &rng)).map { _ in nonEmptyText(maxLength: 8, &rng) }
        }
        let genre = Genre.allCases.randomElement(using: &rng)!
        // Sometimes other cottages too, now and then repeating one or naming home again (Book.cottages copes).
        let alsoIn: [Genre] = (0..<int(0...2, &rng)).map { _ in Genre.allCases.randomElement(using: &rng)! }
        return Book(id: id, title: title, author: nonEmptyText(maxLength: 2 + size, &rng),
                    year: int(0...5, &rng) == 0 ? nil : int(1600...2030, &rng), genre: genre, alsoIn: alsoIn,
                    audience: bool(&rng) ? nil : Audience.allCases.randomElement(using: &rng),
                    isbn13: bool(&rng) ? nil : String((0..<13).map { _ in Character(String(int(0...9, &rng))) }),
                    spice: spice, warnings: warnings,
                    coverID: bool(&rng) ? nil : int(1...20_000_000, &rng),
                    about: bool(&rng) ? nil : text(maxLength: 40, &rng),
                    tags: (0..<int(0...2, &rng)).map { _ in nonEmptyText(maxLength: 2 + size, &rng) })
    }

    static func books(size: Int, _ rng: inout SeededRandom) -> [Book] {
        var out: [Book] = []
        for i in 0..<int(0...(3 + size * 2), &rng) {
            out.append(book(id: "b\(i)", size: size, titles: out.map(\.title), &rng))
        }
        return out
    }

    /// A query that should find `book`: a piece of its title or author, with case flipped and accents
    /// stripped at random, and maybe padded with spaces.
    static func queryFinding(_ book: Book, _ rng: inout SeededRandom) -> String {
        let source = Array(bool(&rng) ? book.title : book.author)
        let start = int(0...(source.count - 1), &rng)
        let end = int(start...(source.count - 1), &rng)
        var q = String(source[start...end])
        // Upper-casing dotless ı gives I, which folds to i, a different letter, so it is left out there.
        if bool(&rng) { q = bool(&rng) && !q.contains("ı") ? q.uppercased() : q.lowercased() }
        if bool(&rng) { q = q.folding(options: .diacriticInsensitive, locale: nil) }
        if bool(&rng) { q = "  " + q + " " }
        return q
    }
}
