#if canImport(AppKit)
import AppKit
import Foundation

/// AppKit renderer that turns tokens into colored `NSAttributedString` / `NSTextStorage`.
public enum SyntaxHighlighter {
    /// Default character budget for live highlighting (large files fall back to plain).
    public static let defaultMaxLength = 250_000

    /// Build a highlighted attributed string.
    public static func highlight(
        _ text: String,
        language: SyntaxLanguage,
        font: NSFont,
        theme: SyntaxTheme = .default,
        maxLength: Int = defaultMaxLength
    ) -> NSAttributedString {
        let nsLength = (text as NSString).length
        let baseAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: theme.plain
        ]

        guard nsLength > 0 else {
            return NSAttributedString(string: text, attributes: baseAttributes)
        }

        let mutable = NSMutableAttributedString(string: text, attributes: baseAttributes)

        if nsLength > maxLength {
            return mutable
        }

        let tokens = SyntaxTokenizer.tokenize(text, language: language)
        apply(tokens: tokens, to: mutable, theme: theme, totalLength: nsLength)
        return mutable
    }

    /// In-place coloring for fast live editing (`NSTextStorage`).
    public static func apply(
        _ textStorage: NSTextStorage,
        language: SyntaxLanguage,
        font: NSFont,
        theme: SyntaxTheme = .default,
        maxLength: Int = defaultMaxLength
    ) {
        let text = textStorage.string
        let nsLength = textStorage.length
        let full = NSRange(location: 0, length: nsLength)

        textStorage.beginEditing()
        defer { textStorage.endEditing() }

        textStorage.setAttributes(
            [
                .font: font,
                .foregroundColor: theme.plain
            ],
            range: full
        )

        guard nsLength > 0, nsLength <= maxLength else { return }

        let tokens = SyntaxTokenizer.tokenize(text, language: language)
        apply(tokens: tokens, to: textStorage, theme: theme, totalLength: nsLength)
    }

    // MARK: - Shared

    private static func apply(
        tokens: [SyntaxToken],
        to storage: NSMutableAttributedString,
        theme: SyntaxTheme,
        totalLength: Int
    ) {
        for token in tokens {
            let range = token.range
            guard range.location != NSNotFound,
                  range.location >= 0,
                  range.length > 0,
                  NSMaxRange(range) <= totalLength else { continue }
            storage.addAttribute(
                .foregroundColor,
                value: theme.color(for: token.kind),
                range: range
            )
        }
    }
}
#endif
