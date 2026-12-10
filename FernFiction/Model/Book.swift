import Foundation

/// A top-level genre. Each one is a cottage in the village.
enum Genre: String, Codable, CaseIterable, Identifiable {
    case romance, romantasy, fantasy, mystery, sciFi, literary, horror, historical, youngAdult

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
        case .youngAdult: "Young Adult"
        }
    }

    var symbol: String {
        switch self {
        case .romance: "heart"
        case .romantasy: "sparkles"
        case .fantasy: "wand.and.stars"
        case .mystery: "magnifyingglass"
        case .sciFi: "moon.stars"
        case .literary: "text.book.closed"
        case .horror: "moon.haze"
        case .historical: "building.columns"
        case .youngAdult: "figure.walk"
        }
    }
}

/// How steamy a book is. `nil` on a book means nobody has reviewed it yet, which is never the same as `.noSpice`.
enum SpiceLevel: Int, Codable, CaseIterable, Comparable {
    case noSpice = 0, mild, moderate, high, explicit

    static func < (a: SpiceLevel, b: SpiceLevel) -> Bool { a.rawValue < b.rawValue }

    var name: String {
        switch self {
        case .noSpice: "No spice"
        case .mild: "Mild"
        case .moderate: "Moderate"
        case .high: "High"
        case .explicit: "Explicit"
        }
    }
}

struct Book: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let author: String
    let year: Int
    let genre: Genre
    /// Only set from a provider record; never typed in by hand.
    let isbn13: String?
    /// `nil` until an admin has reviewed it.
    let spice: SpiceLevel?
    /// `nil` until reviewed. An empty array means reviewed and nothing to warn about.
    let warnings: [String]?

    static let notReviewed = "Not yet reviewed"

    var spiceLabel: String { spice?.name ?? Book.notReviewed }

    var warningsLabel: String {
        guard let warnings else { return Book.notReviewed }
        return warnings.isEmpty ? "None noted" : warnings.joined(separator: ", ")
    }
}
