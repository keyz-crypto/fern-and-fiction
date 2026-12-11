import Foundation
import XCTest

/// Source checks for the taste rules in DESIGN.md. They read the app's Swift files straight from the repo:
/// simulator tests run on the Mac, so the folder next to this file is reachable through #filePath.
final class StyleRuleTests: XCTestCase {
    private struct Source { let name: String; let lines: [String] }

    private func appSources() throws -> [Source] {
        let app = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("FernFiction")
        let files = FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" } ?? []
        XCTAssertFalse(files.isEmpty, "no app sources found at \(app.path)")
        return try files.map {
            Source(name: $0.lastPathComponent,
                   lines: try String(contentsOf: $0, encoding: .utf8).components(separatedBy: "\n"))
        }
    }

    /// Lines that are code, with their 1-based numbers; whole-line comments are skipped.
    private func codeLines(_ source: Source) -> [(Int, String)] {
        source.lines.enumerated()
            .filter { !$0.element.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
            .map { ($0.offset + 1, $0.element) }
    }

    private func matches(_ pattern: String, _ line: String) -> Bool {
        let regex = try! NSRegularExpression(pattern: pattern)
        return regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
    }

    /// DESIGN.md › Typography: all app text is Big Shoulders (`Font.poster`) or Libre Franklin (`Font.reading`).
    /// SF text styles, `.system` fonts, Inter and Roboto make the app read as a stock template.
    func testTextUsesTheBundledPair() throws {
        let banned = [
            #"\.font\(\s*\.(largeTitle|title|title2|title3|headline|subheadline|body|callout|footnote|caption|caption2)\b"#,
            #"\.font\(\s*(Font)?\.system\("#,
            #""(Inter|Roboto)[^"]*""#,
        ]
        var found: [String] = []
        for source in try appSources() {
            for (number, line) in codeLines(source) where banned.contains(where: { matches($0, line) }) {
                found.append("\(source.name):\(number): \(line.trimmingCharacters(in: .whitespaces))")
            }
        }
        XCTAssert(found.isEmpty, "Use Font.reading or Font.poster instead:\n" + found.joined(separator: "\n"))
    }

    /// DESIGN.md › Typography: never emoji as icons. Emoji render differently on every OS and read as childish.
    func testNoEmoji() throws {
        var found: [String] = []
        for source in try appSources() {
            for (number, line) in codeLines(source) {
                let scalars = Array(line.unicodeScalars)
                let emoji = scalars.indices.contains { i in
                    let s = scalars[i]
                    return s.value > 0x7F && (s.properties.isEmojiPresentation
                        || (s.properties.isEmoji && i + 1 < scalars.count && scalars[i + 1].value == 0xFE0F))
                }
                if emoji { found.append("\(source.name):\(number): \(line.trimmingCharacters(in: .whitespaces))") }
            }
        }
        XCTAssert(found.isEmpty, "Use a BlazeView or an SF Symbol instead:\n" + found.joined(separator: "\n"))
    }

    /// DESIGN.md › Colors: screens use Theme's ground, plate and one accent. Raw hex colours live only in
    /// Theme.swift and the `Valley` palette, so every other colour comes from a named token.
    func testRawColoursOnlyInThePalette() throws {
        var found: [String] = []
        for source in try appSources() where source.name != "Theme.swift" {
            var inValley = false
            for (number, line) in codeLines(source) {
                if line.hasPrefix("struct Valley") { inValley = true }
                if inValley { if line == "}" { inValley = false }; continue }
                if matches(#"(UI)?Color\(\s*hex:"#, line) {
                    found.append("\(source.name):\(number): \(line.trimmingCharacters(in: .whitespaces))")
                }
            }
        }
        XCTAssert(found.isEmpty, "Add a token to Theme.swift instead:\n" + found.joined(separator: "\n"))
    }
}
