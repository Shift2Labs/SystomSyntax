import XCTest
@testable import SystomSyntax

#if canImport(AppKit)
import AppKit

final class HighlighterTests: XCTestCase {
    func testHighlightProducesColoredAttributes() {
        let text = #"const answer = 42; // done"#
        let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        let attributed = SyntaxHighlighter.highlight(text, language: .javascript, font: font)

        XCTAssertEqual(attributed.string, text)
        XCTAssertEqual(attributed.length, (text as NSString).length)

        var distinctColors = 0
        attributed.enumerateAttribute(
            .foregroundColor,
            in: NSRange(location: 0, length: attributed.length)
        ) { value, range, _ in
            guard value is NSColor, range.length > 0 else { return }
            distinctColors += 1
        }
        XCTAssertGreaterThan(distinctColors, 1, "expected multiple colored spans")
    }

    func testApplyToTextStorage() {
        let text = #"SELECT * FROM users -- note"#
        let storage = NSTextStorage(string: text)
        let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        SyntaxHighlighter.apply(storage, language: .sql, font: font)
        XCTAssertEqual(storage.string, text)
        XCTAssertGreaterThan(storage.length, 0)
    }

    func testMaxLengthGuardSkipsTokenColors() {
        let text = String(repeating: "keyword ", count: 100)
        let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        let attributed = SyntaxHighlighter.highlight(
            text,
            language: .javascript,
            font: font,
            maxLength: 10
        )
        var colors = Set<NSObject>()
        attributed.enumerateAttribute(
            .foregroundColor,
            in: NSRange(location: 0, length: attributed.length)
        ) { value, _, _ in
            if let color = value as? NSColor {
                colors.insert(color)
            }
        }
        // Only the base plain color should be present when over maxLength.
        XCTAssertEqual(colors.count, 1)
    }

    func testThemeDefaultHasDistinctSemanticColors() {
        let theme = SyntaxTheme.default
        XCTAssertNotEqual(theme.string, theme.comment)
        XCTAssertNotEqual(theme.keyword, theme.number)
        XCTAssertEqual(theme.color(for: .string), theme.string)
    }
}
#endif
