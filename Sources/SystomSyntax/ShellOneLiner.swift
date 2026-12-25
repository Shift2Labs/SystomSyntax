import Foundation

/// A shell command that embeds another language inside a quoted one-liner
/// (e.g. `node -e '...'`, `python3 -c '...'`, `jq '...'`).
public struct ShellOneLiner: Equatable, Sendable {
    public let interpreter: String
    public let flag: String
    /// UTF-16 range covering the interpreter + flag + whitespace before the quote.
    public let prefixRange: NSRange
    public let quoteChar: Character
    /// UTF-16 range of the embedded body (excluding surrounding quotes).
    public let bodyRange: NSRange
    public let body: String
    public let embeddedLanguage: SyntaxLanguage

    public init(
        interpreter: String,
        flag: String,
        prefixRange: NSRange,
        quoteChar: Character,
        bodyRange: NSRange,
        body: String,
        embeddedLanguage: SyntaxLanguage
    ) {
        self.interpreter = interpreter
        self.flag = flag
        self.prefixRange = prefixRange
        self.quoteChar = quoteChar
        self.bodyRange = bodyRange
        self.body = body
        self.embeddedLanguage = embeddedLanguage
    }

    /// Parse a shell one-liner wrapper, if present.
    public static func parse(_ text: String) -> ShellOneLiner? {
        let ns = text as NSString
        let length = ns.length
        guard length > 0 else { return nil }

        var index = 0
        while index < length {
            let ch = ns.character(at: index)
            if ch == 0x20 || ch == 0x09 { // space / tab
                index += 1
            } else {
                break
            }
        }
        guard index < length else { return nil }

        // Optional `env` prefix: `/usr/bin/env node` or `env node`
        var cursor = index
        if let envEnd = matchEnvPrefix(ns, from: cursor) {
            cursor = envEnd
        }

        guard let (interpreter, afterInterp) = matchInterpreter(ns, from: cursor) else {
            return nil
        }
        cursor = skipSpaces(ns, from: afterInterp)

        let language = embeddedLanguage(for: interpreter)
        var flag = ""
        if interpreter == "jq" {
            // jq takes the filter as the first quoted argument (no eval flag).
        } else {
            guard let (matchedFlag, afterFlag) = matchFlag(ns, from: cursor, interpreter: interpreter) else {
                return nil
            }
            flag = matchedFlag
            cursor = skipSpaces(ns, from: afterFlag)
        }

        guard cursor < length else { return nil }
        let quoteScalar = ns.character(at: cursor)
        guard quoteScalar == 0x27 || quoteScalar == 0x22,
              let quoteUnicode = UnicodeScalar(quoteScalar) else { return nil } // ' or "
        let quoteChar = Character(quoteUnicode)
        let openQuoteUTF16 = cursor
        cursor += 1

        guard let quoted = parseQuotedBody(ns, from: cursor, quote: quoteScalar) else {
            return nil
        }

        let prefixRange = NSRange(location: index, length: openQuoteUTF16 - index)
        let bodyRange = NSRange(
            location: quoted.bodyStart,
            length: quoted.bodyEnd - quoted.bodyStart
        )
        let body = quoted.body

        return ShellOneLiner(
            interpreter: interpreter,
            flag: flag,
            prefixRange: prefixRange,
            quoteChar: quoteChar,
            bodyRange: bodyRange,
            body: body,
            embeddedLanguage: language
        )
    }

    // MARK: - Matching helpers

    private static let interpreters: [(String, SyntaxLanguage)] = [
        ("python3", .python),
        ("python", .python),
        ("nodejs", .javascript),
        ("node", .javascript),
        ("typescript", .typescript),
        ("ts-node", .typescript),
        ("bash", .shell),
        ("zsh", .shell),
        ("sh", .shell),
        ("ruby", .shell),
        ("perl", .shell),
        ("jq", .json)
    ]

    private static func embeddedLanguage(for interpreter: String) -> SyntaxLanguage {
        interpreters.first(where: { $0.0 == interpreter })?.1 ?? .shell
    }

    private static func matchEnvPrefix(_ ns: NSString, from index: Int) -> Int? {
        let length = ns.length
        var i = index
        // Skip absolute path to env, e.g. /usr/bin/env
        if ns.character(at: i) == 0x2F { // /
            while i < length {
                let ch = ns.character(at: i)
                if ch == 0x20 || ch == 0x09 { break }
                i += 1
            }
            let token = ns.substring(with: NSRange(location: index, length: i - index))
            if (token as NSString).lastPathComponent == "env" {
                return skipSpaces(ns, from: i)
            }
            return nil
        }
        if matchLiteral(ns, from: i, literal: "env") {
            let after = i + 3
            if after >= length || isBoundary(ns.character(at: after)) {
                return skipSpaces(ns, from: after)
            }
        }
        return nil
    }

    private static func matchInterpreter(_ ns: NSString, from index: Int) -> (String, Int)? {
        // Allow path-qualified interpreters: /usr/bin/node, ./node
        let start = index
        var i = index
        let length = ns.length
        while i < length {
            let ch = ns.character(at: i)
            if ch == 0x20 || ch == 0x09 { break }
            i += 1
        }
        guard i > start else { return nil }
        var token = ns.substring(with: NSRange(location: start, length: i - start))
        token = (token as NSString).lastPathComponent
        for (name, _) in interpreters {
            if token == name {
                return (name, i)
            }
        }
        return nil
    }

    private static func matchFlag(_ ns: NSString, from index: Int, interpreter: String) -> (String, Int)? {
        let flags: [String]
        switch interpreter {
        case "node", "nodejs", "ts-node":
            flags = ["--eval", "-e", "--print", "-p"]
        case "python", "python3":
            flags = ["-c"]
        case "bash", "zsh", "sh":
            flags = ["-c"]
        case "ruby":
            flags = ["-e"]
        case "perl":
            flags = ["-e", "-E"]
        default:
            flags = ["-e", "-c", "--eval"]
        }
        for flag in flags.sorted(by: { $0.count > $1.count }) {
            if matchLiteral(ns, from: index, literal: flag) {
                let after = index + flag.utf16.count
                if after >= ns.length || isBoundary(ns.character(at: after)) {
                    return (flag, after)
                }
            }
        }
        return nil
    }

    private struct QuotedBody {
        let body: String
        let bodyStart: Int
        let bodyEnd: Int
    }

    private static func parseQuotedBody(
        _ ns: NSString,
        from start: Int,
        quote: unichar
    ) -> QuotedBody? {
        let length = ns.length
        var i = start
        var bodyScalars: [unichar] = []

        if quote == 0x27 { // single quote — shell rules: '\'' for embedded quote
            while i < length {
                let ch = ns.character(at: i)
                if ch == 0x27 {
                    // Portable embedded quote: '\'' → end, escaped ', reopen
                    if i + 3 < length,
                       ns.character(at: i + 1) == 0x5C, // \
                       ns.character(at: i + 2) == 0x27, // '
                       ns.character(at: i + 3) == 0x27 { // '
                        bodyScalars.append(0x27)
                        i += 4
                        continue
                    }
                    let body = String(utf16CodeUnits: bodyScalars, count: bodyScalars.count)
                    return QuotedBody(body: body, bodyStart: start, bodyEnd: i)
                }
                bodyScalars.append(ch)
                i += 1
            }
            return nil
        }

        // Double-quoted: honor \" and \\
        while i < length {
            let ch = ns.character(at: i)
            if ch == 0x5C, i + 1 < length { // backslash
                let next = ns.character(at: i + 1)
                bodyScalars.append(ch)
                bodyScalars.append(next)
                i += 2
                continue
            }
            if ch == quote {
                let body = String(utf16CodeUnits: bodyScalars, count: bodyScalars.count)
                return QuotedBody(body: body, bodyStart: start, bodyEnd: i)
            }
            bodyScalars.append(ch)
            i += 1
        }
        return nil
    }

    private static func skipSpaces(_ ns: NSString, from index: Int) -> Int {
        var i = index
        while i < ns.length {
            let ch = ns.character(at: i)
            if ch == 0x20 || ch == 0x09 { i += 1 } else { break }
        }
        return i
    }

    private static func matchLiteral(_ ns: NSString, from index: Int, literal: String) -> Bool {
        let lit = literal as NSString
        let len = lit.length
        guard index + len <= ns.length else { return false }
        return ns.substring(with: NSRange(location: index, length: len)) == literal
    }

    private static func isBoundary(_ ch: unichar) -> Bool {
        ch == 0x20 || ch == 0x09 || ch == 0x0A || ch == 0x0D
            || ch == 0x27 || ch == 0x22
    }
}
