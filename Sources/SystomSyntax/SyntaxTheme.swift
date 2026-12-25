#if canImport(AppKit)
import AppKit
import Foundation

/// Semantic color mapping for each `SyntaxTokenKind`.
/// Uses adaptive system colors so Light Mode and Dark Mode look native.
public struct SyntaxTheme: @unchecked Sendable {
    public let keyword: NSColor
    public let type: NSColor
    public let string: NSColor
    public let number: NSColor
    public let comment: NSColor
    public let property: NSColor
    public let tag: NSColor
    public let variable: NSColor
    public let boolean: NSColor
    public let `operator`: NSColor
    public let punctuation: NSColor
    public let plain: NSColor

    public init(
        keyword: NSColor,
        type: NSColor,
        string: NSColor,
        number: NSColor,
        comment: NSColor,
        property: NSColor,
        tag: NSColor,
        variable: NSColor,
        boolean: NSColor,
        operator: NSColor,
        punctuation: NSColor,
        plain: NSColor
    ) {
        self.keyword = keyword
        self.type = type
        self.string = string
        self.number = number
        self.comment = comment
        self.property = property
        self.tag = tag
        self.variable = variable
        self.boolean = boolean
        self.operator = `operator`
        self.punctuation = punctuation
        self.plain = plain
    }

    /// Crisp, native macOS system-adaptive defaults.
    public static let `default` = SyntaxTheme(
        keyword: .systemPurple,
        type: .systemTeal,
        string: .systemGreen,
        number: .systemOrange,
        comment: .secondaryLabelColor,
        property: .systemBlue,
        tag: .systemIndigo,
        variable: .systemPink,
        boolean: .systemPurple,
        operator: .systemGray,
        punctuation: .tertiaryLabelColor,
        plain: .labelColor
    )

    public func color(for kind: SyntaxTokenKind) -> NSColor {
        switch kind {
        case .keyword: return keyword
        case .type: return type
        case .string: return string
        case .number: return number
        case .comment: return comment
        case .property: return property
        case .tag: return tag
        case .variable: return variable
        case .boolean: return boolean
        case .operator: return `operator`
        case .punctuation: return punctuation
        case .plain: return plain
        }
    }
}
#endif
