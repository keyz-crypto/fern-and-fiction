import Foundation

/// What a reader's note is about (READER-TEST.md section 6). The raw values are the database's allowed topics
/// (`reader_feedback_topic` in the reader-feedback migration); `FeedbackTests` checks the two agree.
enum FeedbackTopic: String, CaseIterable, Identifiable, Codable {
    case choosing, book, problem, other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .choosing: "How I chose a book"
        case .book: "This book's details"
        case .problem: "Something broke"
        case .other: "Anything else"
        }
    }

    /// The question the note box asks.
    var prompt: String {
        switch self {
        case .choosing: "What were you looking for, and how did you find it (or not)?"
        case .book: "What looks wrong or missing? Spice, warnings, the description, a link..."
        case .problem: "What were you doing, and what happened?"
        case .other: "What worked, what got in the way, what you wished it did."
        }
    }
}

/// A note from a reader, and exactly what goes with it. Everything sent is listed in `attachments`, which the form
/// shows before sending: no name, email, location or device ID.
struct FeedbackNote: Equatable {
    var topic: FeedbackTopic
    var message: String
    /// The code the test organiser gave the reader (R1, R2...). Blank means none.
    var testerCode = ""
    /// Where the form was opened: `profile` or `book`.
    var screen: String
    var bookID: String? = nil
    var bookTitle: String? = nil
    var appVersion: String? = nil

    static let maxLength = 2000
    static let maxCodeLength = 12

    var trimmedMessage: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedCode: String { testerCode.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Characters as the database counts them (Unicode scalars).
    var length: Int { trimmedMessage.unicodeScalars.count }

    /// A short code of letters, digits and dashes, as the database allows; blank is fine.
    static func isValidCode(_ code: String) -> Bool {
        code.isEmpty || (code.count <= maxCodeLength
            && code.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-") })
    }

    /// Why the note can't be sent yet, or `nil` when it can.
    var problem: String? {
        if trimmedMessage.isEmpty { return "Write a note first." }
        if length > Self.maxLength { return "Keep it under 2,000 characters. It's \(length.formatted()) now." }
        if !Self.isValidCode(trimmedCode) {
            return "A tester code is up to 12 letters, numbers or dashes, like R3."
        }
        return nil
    }

    var canSend: Bool { problem == nil }

    /// Everything that goes with the message, in words.
    var attachments: [String] {
        var lines = ["Topic: \(topic.label)"]
        lines.append(trimmedCode.isEmpty ? "No tester code" : "Tester code: \(trimmedCode)")
        if let bookTitle { lines.append("Sent from the page for \(bookTitle)") } else { lines.append("Sent from \(screen.capitalized)") }
        if let appVersion { lines.append("App version \(appVersion)") }
        return lines
    }

    /// The note as plain text, for sharing by message or email when it can't be sent.
    var shareText: String {
        (["Fern & Fiction feedback", ""] + attachments + ["", trimmedMessage]).joined(separator: "\n")
    }

    /// The row for `reader_feedback`. Fields the database would refuse are left out rather than failing the note.
    var payload: Payload {
        Payload(topic: topic.rawValue,
                message: trimmedMessage,
                tester_code: trimmedCode.isEmpty ? nil : trimmedCode,
                screen: screen.range(of: "^[a-z-]{1,24}$", options: .regularExpression) != nil ? screen : nil,
                book_id: bookID.flatMap { (1...200).contains($0.unicodeScalars.count) ? $0 : nil },
                book_title: bookTitle.flatMap { $0.isEmpty ? nil : String(String.UnicodeScalarView($0.unicodeScalars.prefix(300))) },
                app_version: appVersion.flatMap {
                    $0.range(of: "^[0-9A-Za-z .()-]{1,32}$", options: .regularExpression) != nil ? $0 : nil
                })
    }

    struct Payload: Encodable, Equatable {
        let topic: String
        let message: String
        let tester_code: String?
        let screen: String?
        let book_id: String?
        let book_title: String?
        let app_version: String?
    }

    /// "0.1.0 (1)" from the bundle, or `nil` if it isn't set.
    static func appVersion(bundle: Bundle = .main) -> String? {
        guard let short = bundle.infoDictionary?["CFBundleShortVersionString"] as? String, !short.isEmpty,
              !short.contains("$(") else { return nil }
        let build = bundle.infoDictionary?["CFBundleVersion"] as? String
        return build.map { $0.isEmpty || $0.contains("$(") ? short : "\(short) (\($0))" } ?? short
    }
}

/// Somewhere a note can be sent.
protocol FeedbackSending: Sendable {
    func send(_ note: FeedbackNote) async throws
}

enum FeedbackError: Error, LocalizedError, Equatable {
    /// The hourly cap (100 notes) was reached.
    case busy
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .busy: "A lot of notes came in this hour, so this one wasn't sent. Try again later, or share it instead."
        case .http(let status): "The feedback server answered with HTTP \(status), so this note wasn't sent."
        }
    }
}

/// Adds a note to `reader_feedback` through Supabase's REST API, as a guest. Guests may insert but never read, so
/// the request asks for no row back.
struct SupabaseFeedback: FeedbackSending {
    let config: SupabaseConfig
    var transport: @Sendable (URLRequest) async throws -> (Data, URLResponse) = { try await URLSession.shared.data(for: $0) }

    func request(for note: FeedbackNote) throws -> URLRequest {
        var request = URLRequest(url: config.url.appending(path: "rest/v1/reader_feedback"), timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue(config.key, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        request.httpBody = try JSONEncoder().encode(note.payload)
        return request
    }

    func send(_ note: FeedbackNote) async throws {
        let (data, response) = try await transport(try request(for: note))
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard !(200...299).contains(status) else { return }
        // PostgREST reports the database's error code; 54000 is the hourly cap.
        struct DatabaseError: Decodable { let code: String? }
        if (try? JSONDecoder().decode(DatabaseError.self, from: data))?.code == "54000" {
            throw FeedbackError.busy
        }
        throw FeedbackError.http(status)
    }

    /// The app's sender, or `nil` without a Supabase config (and with `-catalog sample`, as for screenshots).
    static func forApp(bundle: Bundle = .main, defaults: UserDefaults = .standard) -> SupabaseFeedback? {
        guard defaults.string(forKey: "catalog") != "sample", let config = SupabaseConfig(info: bundle.infoDictionary)
        else { return nil }
        return SupabaseFeedback(config: config)
    }
}
