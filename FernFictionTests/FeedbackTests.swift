import XCTest
@testable import FernFiction

/// The reader-test feedback form's note: what it sends, what it refuses, and how it reaches Supabase.
final class FeedbackTests: XCTestCase {
    private let config = SupabaseConfig(url: URL(string: "https://example.supabase.co")!, key: "publishable-key")

    private func note(_ message: String = "Searched cosy, found two.", code: String = "R1") -> FeedbackNote {
        FeedbackNote(topic: .choosing, message: message, testerCode: code, screen: "profile", appVersion: "0.1.0 (1)")
    }

    private func migrationSQL() throws -> String {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("supabase/migrations/20261214160000_reader_feedback.sql")
        return try String(contentsOf: url, encoding: .utf8)
    }

    func testTopicsMatchTheDatabase() throws {
        let sql = try migrationSQL()
        let check = try XCTUnwrap(sql.range(of: #"topic in \(([^)]*)\)"#, options: .regularExpression))
        let topics = sql[check].split(separator: "(")[1].split(separator: ")")[0]
            .split(separator: ",").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " '")) }
        XCTAssertEqual(FeedbackTopic.allCases.map(\.rawValue), topics)
    }

    func testANoteNeedsWordsAndAShortCode() {
        XCTAssertTrue(note().canSend)
        XCTAssertTrue(note(code: "").canSend, "the tester code is optional")
        XCTAssertTrue(note(code: "  r-12 ").canSend, "spaces around a code are trimmed")
        XCTAssertFalse(note(" \n\t ").canSend, "a blank note")
        XCTAssertFalse(note(String(repeating: "a", count: 2001)).canSend, "over 2,000 characters")
        XCTAssertTrue(note(String(repeating: "a", count: 2000)).canSend, "exactly 2,000 characters")
        XCTAssertTrue(note("  " + String(repeating: "a", count: 2000) + "\n").canSend, "spaces around don't count")
        XCTAssertFalse(note(code: "jane@example.com").canSend, "an email address is not a code")
        XCTAssertFalse(note(code: "R1234567890123").canSend, "a code over 12 characters")
        XCTAssertFalse(note(code: "R\u{0663}").canSend, "a code is ASCII only, as the database allows")
        XCTAssertEqual(note(" ").problem, "Write a note first.")
    }

    func testTheFormListsEverythingThatIsSent() {
        var n = note()
        XCTAssertEqual(n.attachments, ["Topic: How I chose a book", "Tester code: R1", "Sent from Profile",
                                       "App version 0.1.0 (1)"])
        n = FeedbackNote(topic: .book, message: "Spice looks low.", screen: "book", bookID: "fourth-wing",
                         bookTitle: "Fourth Wing", appVersion: nil)
        XCTAssertEqual(n.attachments, ["Topic: This book's details", "No tester code",
                                       "Sent from the page for Fourth Wing"])

        // Every field in the payload is one the form lists: nothing is sent that the reader wasn't shown.
        let json = try! JSONSerialization.jsonObject(with: JSONEncoder().encode(n.payload)) as! [String: Any]
        XCTAssertEqual(Set(json.keys), ["topic", "message", "screen", "book_id", "book_title"])
        XCTAssertEqual(json["message"] as? String, "Spice looks low.")
    }

    func testFieldsTheDatabaseWouldRefuseAreLeftOut() {
        let n = FeedbackNote(topic: .other, message: "  Hi  ", testerCode: " ", screen: "Not A Screen",
                             bookID: String(repeating: "x", count: 201), bookTitle: String(repeating: "t", count: 400),
                             appVersion: "1.0\u{1F600}")
        let p = n.payload
        XCTAssertEqual(p.message, "Hi")
        XCTAssertNil(p.tester_code)
        XCTAssertNil(p.screen)
        XCTAssertNil(p.book_id)
        XCTAssertEqual(p.book_title?.unicodeScalars.count, 300)
        XCTAssertNil(p.app_version)
    }

    func testSharingIncludesTheSameDetails() {
        let text = note().shareText
        XCTAssertTrue(text.hasPrefix("Fern & Fiction feedback\n"))
        XCTAssertTrue(text.contains("Tester code: R1"))
        XCTAssertTrue(text.hasSuffix("Searched cosy, found two."))
    }

    func testRequestIsAGuestInsertThatAsksForNothingBack() throws {
        let request = try SupabaseFeedback(config: config).request(for: note())
        XCTAssertEqual(request.url?.absoluteString, "https://example.supabase.co/rest/v1/reader_feedback")
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.value(forHTTPHeaderField: "apikey"), "publishable-key")
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        // Guests may not read the table, so the insert must not ask for the row back.
        XCTAssertEqual(request.value(forHTTPHeaderField: "Prefer"), "return=minimal")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try XCTUnwrap(request.httpBody)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(json["topic"] as? String, "choosing")
        XCTAssertEqual(json["tester_code"] as? String, "R1")
    }

    private func sender(status: Int, body: String = "") -> SupabaseFeedback {
        SupabaseFeedback(config: config) { request in
            (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
    }

    func testSendingReportsWhatHappened() async throws {
        try await sender(status: 201).send(note())

        do {
            try await sender(status: 500, body: #"{"code":"54000","message":"Too much feedback","details":null,"hint":null}"#)
                .send(note())
            XCTFail("the hourly cap should be reported")
        } catch let error as FeedbackError {
            XCTAssertEqual(error, .busy)
        }

        do {
            try await sender(status: 401, body: #"{"message":"Invalid API key"}"#).send(note())
            XCTFail("a refused key should be reported")
        } catch let error as FeedbackError {
            XCTAssertEqual(error, .http(401))
        }
    }

    func testNoServerMeansNoSender() {
        let defaults = UserDefaults(suiteName: "FeedbackTests")!
        defaults.removePersistentDomain(forName: "FeedbackTests")
        XCTAssertNil(SupabaseFeedback.forApp(bundle: Bundle(for: FeedbackTests.self), defaults: defaults))
    }
}
