import XCTest
@testable import FernFiction

/// The quiz rules in QUIZ.md (approved 15 Dec 2026), each checked on a small fixed catalog.
final class QuizTests: XCTestCase {
    private func book(_ id: String, author: String = "A", year: Int? = 2000, genre: Genre = .romance,
                      alsoIn: [Genre] = [], audience: Audience? = .adult, spice: SpiceLevel? = .mild,
                      warnings: [String]? = [], pages: Int? = 350) -> Book {
        Book(id: id, title: id, author: author, year: year, genre: genre, alsoIn: alsoIn, audience: audience,
             isbn13: nil, spice: spice, warnings: warnings, pageCount: pages)
    }

    private func ids(_ section: QuizSection?) -> [String] { section?.picks.map(\.book.id) ?? [] }

    private func section(_ results: QuizResults, _ genre: Genre) -> QuizSection? {
        results.sections.first { $0.genre == genre }
    }

    /// Must-match answers: a book breaking any of them never appears, whatever else it scores.
    func testABookBreakingAMustMatchAnswerNeverAppears() {
        let books = [
            book("ok", spice: .mild, warnings: ["War"]),
            book("too-spicy", spice: .high, pages: 500),
            book("avoided", warnings: ["Cheating"], pages: 500),
            book("young", audience: .youngAdult, pages: 500),
            book("elsewhere", genre: .horror, pages: 500),
        ]
        let answers = QuizAnswers(cottages: [.romance], spiceCeiling: .moderate, avoid: ["Cheating"],
                                  audience: .adult, length: .long)
        let results = Quiz.picks(from: books, answers: answers)
        XCTAssertEqual(results.sections.map(\.genre), [.romance])
        XCTAssertEqual(ids(section(results, .romance)), ["ok"])
        XCTAssertEqual(Quiz.picks(from: books, answers: answers, showUnreviewed: true).sections[0].picks.map(\.id), ["ok"],
                       "showing unreviewed books never brings back one that breaks an answer")
    }

    /// Property run: for any answers, every pick meets every must-match answer it was asked about, or (only when
    /// the reader asked for them) is marked as not yet reviewed for it.
    func testEveryPickMeetsEveryMustMatchAnswer() {
        var rng = SplitMix(seed: 7)
        let warnings = ["War", "Cheating", "Suicide"]
        for run in 0..<300 {
            let books = (0..<30).map { i in
                book("b\(i)", author: "A\(rng.next() % 5)", year: rng.chance(0.2) ? nil : 1900 + Int(rng.next() % 125),
                     genre: Genre.allCases[Int(rng.next() % 8)],
                     alsoIn: rng.chance(0.3) ? [Genre.allCases[Int(rng.next() % 8)]] : [],
                     audience: rng.chance(0.3) ? nil : (rng.chance(0.5) ? .adult : .youngAdult),
                     spice: rng.chance(0.3) ? nil : SpiceLevel(rawValue: Int(rng.next() % 5)),
                     warnings: rng.chance(0.3) ? nil : warnings.filter { _ in rng.chance(0.3) },
                     pages: rng.chance(0.2) ? nil : 100 + Int(rng.next() % 600))
            }
            let answers = QuizAnswers(
                cottages: Set(Genre.allCases.filter { _ in rng.chance(0.3) }),
                spiceCeiling: rng.chance(0.5) ? SpiceLevel(rawValue: Int(rng.next() % 5)) : nil,
                avoid: Set(warnings.filter { _ in rng.chance(0.3) }),
                audience: rng.chance(0.5) ? (rng.chance(0.5) ? .adult : .youngAdult) : nil,
                length: rng.chance(0.5) ? QuizLength.allCases[Int(rng.next() % 3)] : nil,
                era: rng.chance(0.5) ? QuizEra.allCases[Int(rng.next() % 3)] : nil,
                lovedBookID: rng.chance(0.4) ? "b\(rng.next() % 30)" : nil,
                seed: rng.next())
            for showUnreviewed in [false, true] {
                let results = Quiz.picks(from: books, answers: answers, showUnreviewed: showUnreviewed)
                var seen = Set<String>()
                for section in results.sections {
                    XCTAssertLessThanOrEqual(section.picks.count, Quiz.perCottage, "run \(run)")
                    for pick in section.picks {
                        let b = pick.book
                        XCTAssertTrue(seen.insert(b.id).inserted, "run \(run): \(b.id) appears twice")
                        XCTAssertNotEqual(b.id, answers.lovedBookID, "run \(run): the loved book is picked back")
                        XCTAssertTrue(answers.cottages.isEmpty || !answers.cottages.isDisjoint(with: b.cottages))
                        if let c = answers.spiceCeiling {
                            if let s = b.spice { XCTAssertLessThanOrEqual(s.rawValue, c.rawValue, "run \(run)") }
                            else if c != .explicit { XCTAssertTrue(showUnreviewed && pick.unreviewed.contains("spice")) }
                        }
                        if !answers.avoid.isEmpty {
                            if let w = b.warnings { XCTAssertTrue(answers.avoid.isDisjoint(with: w), "run \(run)") }
                            else { XCTAssertTrue(showUnreviewed && pick.unreviewed.contains("warnings")) }
                        }
                        if let a = answers.audience {
                            if let theirs = b.audience { XCTAssertEqual(theirs, a, "run \(run)") }
                            else { XCTAssertTrue(showUnreviewed && pick.unreviewed.contains("audience")) }
                        }
                        XCTAssertEqual(pick.score, pick.reasons.map(\.points).reduce(0, +))
                    }
                    let scores = section.picks.map(\.score)
                    XCTAssertEqual(scores, scores.sorted(by: >), "run \(run): picks out of score order")
                }
            }
        }
    }

    /// Unreviewed books are left out when an answer needs a review, counted, and come back marked on request.
    func testUnreviewedBooksAreLeftOutCountedAndShownOnRequest() {
        let books = [
            book("reviewed", spice: .noSpice),
            book("no-spice-review", spice: nil),
            book("no-review-at-all", audience: nil, spice: nil, warnings: nil),
            book("too-spicy", spice: .explicit),
        ]
        let answers = QuizAnswers(cottages: [.romance], spiceCeiling: .mild)
        let strict = Quiz.picks(from: books, answers: answers)
        XCTAssertEqual(ids(strict.sections[0]), ["reviewed"])
        XCTAssertEqual(strict.heldBack, 2)
        XCTAssertEqual(strict.sections[0].heldBackFor, "spice")
        XCTAssertEqual(strict.sections[0].shortfall, "Only 1 Romance book fits. 2 more aren't reviewed for spice yet.")

        let wide = Quiz.picks(from: books, answers: answers, showUnreviewed: true)
        XCTAssertEqual(Set(ids(wide.sections[0])), ["reviewed", "no-spice-review", "no-review-at-all"])
        XCTAssertEqual(ids(wide.sections[0]).first, "reviewed", "fully reviewed books come first among equals")
        XCTAssertEqual(wide.sections[0].picks.first { $0.id == "no-spice-review" }?.unreviewed, ["spice"])
        XCTAssertEqual(wide.heldBack, 0)
    }

    /// A reader who skips the questions that need reviews sees every book, reviewed or not.
    func testSkippingReviewQuestionsShowsEveryBook() {
        let books = [book("a", audience: nil, spice: nil, warnings: nil), book("b")]
        let results = Quiz.picks(from: books, answers: QuizAnswers(cottages: [.romance]))
        XCTAssertEqual(Set(ids(results.sections[0])), ["a", "b"])
        XCTAssertTrue(results.sections[0].picks.allSatisfy(\.unreviewed.isEmpty))
        XCTAssertEqual(results.heldBack, 0)
    }

    /// The points in QUIZ.md section 4, and why lines that match them.
    func testWhyLinesMatchTheScores() throws {
        let loved = book("Loved", author: "Rebecca Yarros", genre: .romantasy, alsoIn: [.fantasy], spice: .high)
        let pick = book("Pick", author: "Rebecca Yarros, Someone Else", year: 2023, genre: .romantasy,
                        alsoIn: [.fantasy], spice: .explicit, pages: 517)
        let answers = QuizAnswers(cottages: [.romantasy], spiceCeiling: nil, avoid: ["Suicide"], audience: .adult,
                                  length: .long, era: .recent, lovedBookID: "Loved")
        let results = Quiz.picks(from: [loved, pick], answers: answers)
        let only = try XCTUnwrap(results.sections.first?.picks.first)
        XCTAssertEqual(only.reasons, [
            QuizReason(text: "Romantasy (you chose it)", points: 2),
            QuizReason(text: "None of the warnings you avoid"),
            QuizReason(text: "Written for adults (as you asked)"),
            QuizReason(text: "517 pages, a long one", points: 2),
            QuizReason(text: "First published 2023, a recent one", points: 1),
            QuizReason(text: "Like Loved: same author, also Romantasy and Fantasy, similar spice", points: 6),
        ])
        XCTAssertEqual(only.score, 11)
        XCTAssertEqual(results.sections[0].picks.map(\.id), ["Pick"], "the loved book is never picked back")
    }

    /// Missing facts say so and score nothing; a mismatch states the fact without claiming it fits.
    func testMissingFactsSaySoAndScoreNothing() {
        let answers = QuizAnswers(length: .short, era: .classic)
        let unknown = Quiz.reasons(for: book("u", year: nil, pages: nil), answers: answers, loved: nil)
        XCTAssertEqual(unknown.dropFirst().map(\.text), ["Length unknown", "Year first published unknown"])
        XCTAssertEqual(unknown.dropFirst().map(\.points), [0, 0])
        XCTAssertEqual(unknown.dropFirst().map(\.fits), [false, false], "an unknown is never shown as a fit")
        let mismatch = Quiz.reasons(for: book("m", year: 2001, pages: 600), answers: answers, loved: nil)
        XCTAssertEqual(mismatch.dropFirst().map(\.text), ["600 pages", "First published 2001"])
        XCTAssertEqual(mismatch.dropFirst().map(\.points), [0, 0])
        XCTAssertEqual(mismatch.dropFirst().map(\.fits), [false, false], "a mismatch is never shown as a fit")
    }

    /// Up to five per cottage, never padded; a book standing in two chosen cottages appears once, under its home.
    func testFivePerCottageNoPaddingAndNoRepeats() {
        let books = (0..<8).map { book("r\($0)") } + [
            book("both", genre: .fantasy, alsoIn: [.romance]),
            book("also-only", genre: .horror, alsoIn: [.fantasy]),
        ]
        let results = Quiz.picks(from: books, answers: QuizAnswers(cottages: [.romance, .fantasy]))
        XCTAssertEqual(results.sections.map(\.genre), [.romance, .fantasy], "sections in village order")
        XCTAssertEqual(section(results, .romance)?.picks.count, 5)
        XCTAssertFalse(ids(section(results, .romance)).contains("both"))
        XCTAssertEqual(Set(ids(section(results, .fantasy))), ["both", "also-only"], "two picks, not padded to five")
        XCTAssertEqual(section(results, .fantasy)?.shortfall, "Only 2 Fantasy books fit.")
        XCTAssertEqual(ids(section(results, .fantasy)).first, "both", "home cottage (2 points) before also-in (1)")
    }

    /// "Surprise me" (no cottage chosen) gives every cottage a section.
    func testSurpriseMeCoversEveryCottage() {
        let results = Quiz.picks(from: [book("a", genre: .horror)], answers: QuizAnswers())
        XCTAssertEqual(results.sections.map(\.genre), Genre.allCases)
        XCTAssertEqual(ids(section(results, .horror)), ["a"])
        XCTAssertEqual(section(results, .mystery)?.shortfall, "No Mystery & Thriller books fit your answers.")
    }

    /// The shuffle among equals is fixed for a run (reopening doesn't reshuffle) and changes with a new run.
    func testShuffleIsFixedPerRun() {
        let books = (0..<40).map { book("b\($0)") }
        var answers = QuizAnswers(cottages: [.romance], seed: 42)
        let first = ids(Quiz.picks(from: books, answers: answers).sections[0])
        XCTAssertEqual(ids(Quiz.picks(from: books.reversed(), answers: answers).sections[0]), first,
                       "same run, same order, whatever order the catalog arrives in")
        let others = (1...5).map { seed -> [String] in
            answers.seed = 42 + UInt64(seed)
            return ids(Quiz.picks(from: books, answers: answers).sections[0])
        }
        XCTAssertTrue(others.contains { $0 != first }, "\"Show me others\" gives a fresh set")
    }

    /// Picks tied with the last place are a draw, and say so; "Show 5 others" pages through every tied book,
    /// keeping picks that scored higher in place.
    func testTiedPicksAreADrawThatSaysSoAndPagesThroughEveryTie() throws {
        let long = book("long", pages: 600)
        let tied = (0..<12).map { book("t\($0)", pages: 200) }
        let answers = QuizAnswers(cottages: [.romance], length: .long, seed: 3)
        var seen = Set<String>()
        for page in 0..<3 {
            let section = try XCTUnwrap(Quiz.picks(from: [long] + tied, answers: answers, pages: [.romance: page]).sections.first)
            XCTAssertEqual(section.picks.first?.id, "long", "a higher score keeps its place on every page")
            XCTAssertEqual(section.picks.count, 5)
            XCTAssertEqual(section.fitCount, 13)
            XCTAssertEqual(section.draw?.from, 12)
            XCTAssertEqual(section.draw?.shown, 4)
            XCTAssertEqual(section.drawNote, "13 Romance books fit. The last 4 shown are a random handful of the 12 that fit equally well.")
            XCTAssertNil(section.shortfall)
            seen.formUnion(section.picks.dropFirst().map(\.id))
        }
        XCTAssertEqual(seen, Set(tied.map(\.id)), "three pages of four show all twelve tied books")

        let allTied = try XCTUnwrap(Quiz.picks(from: tied, answers: QuizAnswers(cottages: [.romance])).sections.first)
        XCTAssertEqual(allTied.drawNote, "12 Romance books fit your answers equally well. These 5 are a random handful of them.")

        let ranked = (0..<6).map { book("r\($0)", pages: $0 < 5 ? 600 : 200) }
        let noDraw = try XCTUnwrap(Quiz.picks(from: ranked, answers: answers).sections.first)
        XCTAssertNil(noDraw.draw, "when the five places are earned, nothing is drawn")
        XCTAssertNil(noDraw.drawNote)
    }

    func testLengthAndEraLines() {
        XCTAssertEqual([299, 300, 450, 451].map { QuizLength.of(pages: $0) }, [.short, .medium, .medium, .long])
        XCTAssertEqual([1959, 1960, 2009, 2010].map { QuizEra.of(year: $0) }, [.classic, .modern, .modern, .recent])
    }

    /// Answers stay on the phone; "Forget my quiz answers" and turning remembering off clear them.
    func testForgettingClearsEverything() throws {
        let suite = "QuizTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let memory = QuizMemory(defaults: defaults)
        let answers = QuizAnswers(cottages: [.horror], spiceCeiling: .mild, avoid: ["War"], audience: .adult,
                                  length: .short, era: .recent, lovedBookID: "x", seed: 9)

        XCTAssertTrue(memory.remembers, "remembering is on until the reader turns it off")
        XCTAssertFalse(memory.remembersWarnings, "warnings to avoid are kept only when the reader asks")
        memory.save(answers)
        var withoutWarnings = answers
        withoutWarnings.avoid = []
        XCTAssertEqual(memory.load(), withoutWarnings, "everything but the warnings is remembered")

        memory.remembersWarnings = true
        memory.save(answers)
        XCTAssertEqual(memory.load(), answers)
        memory.remembersWarnings = false
        XCTAssertEqual(memory.load(), withoutWarnings, "turning it off forgets the warnings already kept")
        memory.remembersWarnings = true
        memory.save(answers)

        memory.forget()
        XCTAssertNil(memory.load())
        XCTAssertFalse(memory.hasAnswers)

        memory.save(answers)
        memory.remembers = false
        XCTAssertFalse(memory.hasAnswers, "turning remembering off forgets")
        memory.save(answers)
        XCTAssertFalse(memory.hasAnswers, "nothing is saved while remembering is off")
        XCTAssertEqual(defaults.dictionaryRepresentation().keys.filter { $0.hasPrefix("quiz") }.sorted(),
                       ["quizRemember", "quizRememberWarnings"], "only the two switches are left")
    }
}

/// A small seeded generator so property runs repeat exactly.
private struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func chance(_ p: Double) -> Bool { Double(next() % 10_000) / 10_000 < p }
}
