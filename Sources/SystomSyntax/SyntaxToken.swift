import Foundation

/// Semantic classification of a highlighted span.
public enum SyntaxTokenKind: String, CaseIterable, Sendable {
    case keyword
    case type
    case string
    case number
    case comment
    case property
    case tag
    case variable
    case boolean
    case `operator`
    case punctuation
    case plain
}

/// A non-overlapping token span expressed as a UTF-16 `NSRange`
/// suitable for `NSAttributedString` / `NSTextStorage`.
public struct SyntaxToken: Equatable, Sendable {
    public let kind: SyntaxTokenKind
    public let range: NSRange

    public init(kind: SyntaxTokenKind, range: NSRange) {
        self.kind = kind
        self.range = range
    }
}
