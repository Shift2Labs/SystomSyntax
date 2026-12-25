import Foundation

/// Single-pass / longest-match tokenizer producing non-overlapping UTF-16 token spans.
public enum SyntaxTokenizer {
    /// Tokenize `text` for `language`. Comments and strings always win over keywords.
    public static func tokenize(_ text: String, language: SyntaxLanguage) -> [SyntaxToken] {
        guard !text.isEmpty else { return [] }

        if language == .shell, let oneLiner = ShellOneLiner.parse(text) {
            return tokenizeShellOneLiner(text, oneLiner: oneLiner)
        }

        return tokenizeCore(text, language: language)
    }

    // MARK: - Core

    private static func tokenizeCore(_ text: String, language: SyntaxLanguage) -> [SyntaxToken] {
        if language == .plainText {
            let length = (text as NSString).length
            guard length > 0 else { return [] }
            return [SyntaxToken(kind: .plain, range: NSRange(location: 0, length: length))]
        }

        let def = LanguageDefinition.definition(for: language)
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)
        guard full.length > 0 else { return [] }

        var occupied = OccupancyMap(length: full.length)
        var tokens: [SyntaxToken] = []

        // 1. Comments (highest precedence with strings)
        collectComments(ns: ns, full: full, def: def, occupied: &occupied, tokens: &tokens)

        // 2. Strings (and JSON property keys refined later)
        collectStrings(ns: ns, full: full, def: def, occupied: &occupied, tokens: &tokens)

        // 3. Extra patterns (CDATA, macros, markdown, etc.)
        for extra in def.extraPatterns {
            applyPattern(
                extra.pattern,
                kind: extra.kind,
                options: extra.options,
                ns: ns,
                full: full,
                occupied: &occupied,
                tokens: &tokens
            )
        }

        // 4. Property / tag / variable patterns
        if let pattern = def.propertyPattern {
            applyPattern(pattern, kind: .property, options: [.anchorsMatchLines], ns: ns, full: full, occupied: &occupied, tokens: &tokens)
        }
        if let pattern = def.tagPattern {
            applyPattern(pattern, kind: .tag, options: [.anchorsMatchLines], ns: ns, full: full, occupied: &occupied, tokens: &tokens)
        }
        if let pattern = def.variablePattern {
            applyPattern(pattern, kind: .variable, options: [], ns: ns, full: full, occupied: &occupied, tokens: &tokens)
        }

        // 5. Numbers
        if !def.numberPattern.isEmpty {
            applyPattern(def.numberPattern, kind: .number, options: [], ns: ns, full: full, occupied: &occupied, tokens: &tokens)
        }

        // 6. Keywords / types / booleans via identifier scan
        collectIdentifiers(ns: ns, full: full, def: def, occupied: &occupied, tokens: &tokens)

        // 7. Operators / punctuation
        if let pattern = def.operatorPattern {
            applyPattern(pattern, kind: .operator, options: [], ns: ns, full: full, occupied: &occupied, tokens: &tokens)
        }
        if let pattern = def.punctuationPattern {
            applyPattern(pattern, kind: .punctuation, options: [], ns: ns, full: full, occupied: &occupied, tokens: &tokens)
        }

        // JSON / YAML / TOML: refine string tokens that are object keys into `.property`
        if language == .json || language == .yaml || language == .toml {
            refinePropertyStrings(ns: ns, tokens: &tokens)
        }

        // Shell: surface `$VAR` interpolations inside double-quoted strings.
        if language == .shell {
            refineShellStringVariables(ns: ns, tokens: &tokens)
        }

        tokens.sort { $0.range.location < $1.range.location ||
            ($0.range.location == $1.range.location && $0.range.length > $1.range.length) }
        return mergeNonOverlapping(tokens, length: full.length)
    }

    private static func tokenizeShellOneLiner(_ text: String, oneLiner: ShellOneLiner) -> [SyntaxToken] {
        let ns = text as NSString
        let length = ns.length
        let bodyStart = oneLiner.bodyRange.location
        let bodyEnd = NSMaxRange(oneLiner.bodyRange)

        // Surrounding quotes sit immediately outside `bodyRange`.
        let quoteOpen = bodyStart > 0 ? bodyStart - 1 : bodyStart
        let quoteCloseExclusive = bodyEnd < length ? bodyEnd + 1 : bodyEnd

        var tokens = tokenizeCore(text, language: .shell)

        // Drop shell tokens overlapping the quoted region (outer string would hide the body).
        tokens.removeAll { token in
            let start = token.range.location
            let end = NSMaxRange(token.range)
            return end > quoteOpen && start < quoteCloseExclusive
        }

        if quoteOpen < bodyStart {
            tokens.append(SyntaxToken(kind: .string, range: NSRange(location: quoteOpen, length: 1)))
        }
        if quoteCloseExclusive > bodyEnd {
            tokens.append(SyntaxToken(kind: .string, range: NSRange(location: bodyEnd, length: 1)))
        }

        let embedded = tokenizeCore(oneLiner.body, language: oneLiner.embeddedLanguage)
        for token in embedded {
            let shifted = NSRange(location: token.range.location + bodyStart, length: token.range.length)
            guard shifted.location >= 0, NSMaxRange(shifted) <= length else { continue }
            tokens.append(SyntaxToken(kind: token.kind, range: shifted))
        }

        tokens.sort { $0.range.location < $1.range.location }
        return mergeNonOverlapping(tokens, length: length)
    }

    // MARK: - Collectors

    private static func collectComments(
        ns: NSString,
        full: NSRange,
        def: LanguageDefinition,
        occupied: inout OccupancyMap,
        tokens: inout [SyntaxToken]
    ) {
        if let block = def.blockComment {
            scanDelimited(
                ns: ns,
                full: full,
                open: block.open,
                close: block.close,
                escape: false,
                multiline: true,
                kind: .comment,
                occupied: &occupied,
                tokens: &tokens
            )
        }
        if let line = def.lineComment {
            scanLineComment(ns: ns, full: full, marker: line, occupied: &occupied, tokens: &tokens)
        }
    }

    private static func collectStrings(
        ns: NSString,
        full: NSRange,
        def: LanguageDefinition,
        occupied: inout OccupancyMap,
        tokens: inout [SyntaxToken]
    ) {
        // Longer openers first (""" before ")
        let rules = def.stringRules.sorted { $0.open.count > $1.open.count }
        for rule in rules {
            scanDelimited(
                ns: ns,
                full: full,
                open: rule.open,
                close: rule.close,
                escape: rule.escape,
                multiline: rule.multiline,
                kind: .string,
                occupied: &occupied,
                tokens: &tokens
            )
        }
    }

    private static func collectIdentifiers(
        ns: NSString,
        full: NSRange,
        def: LanguageDefinition,
        occupied: inout OccupancyMap,
        tokens: inout [SyntaxToken]
    ) {
        let length = full.length
        var i = full.location
        while i < length {
            if occupied.isOccupied(i) {
                i += 1
                continue
            }
            let ch = ns.character(at: i)
            if isIdentStart(ch) {
                let start = i
                i += 1
                while i < length && !occupied.isOccupied(i) && isIdentContinue(ns.character(at: i)) {
                    i += 1
                }
                let range = NSRange(location: start, length: i - start)
                if occupied.overlaps(range) { continue }
                var word = ns.substring(with: range)
                if def.caseInsensitive {
                    word = word.uppercased()
                }
                let kind: SyntaxTokenKind?
                if def.booleans.contains(word) || (def.caseInsensitive && def.booleans.contains(word.uppercased())) {
                    kind = .boolean
                } else if def.keywords.contains(word) || (def.caseInsensitive && def.keywords.contains(word.uppercased())) {
                    kind = .keyword
                } else if def.types.contains(word) || (def.caseInsensitive && def.types.contains(word.uppercased())) {
                    kind = .type
                } else {
                    kind = nil
                }
                if let kind {
                    occupied.mark(range)
                    tokens.append(SyntaxToken(kind: kind, range: range))
                }
            } else {
                i += 1
            }
        }
    }

    // MARK: - Scanners

    private static func scanDelimited(
        ns: NSString,
        full: NSRange,
        open: String,
        close: String,
        escape: Bool,
        multiline: Bool,
        kind: SyntaxTokenKind,
        occupied: inout OccupancyMap,
        tokens: inout [SyntaxToken]
    ) {
        let openNS = open as NSString
        let closeNS = close as NSString
        let openLen = openNS.length
        let closeLen = closeNS.length
        guard openLen > 0, closeLen > 0 else { return }

        var i = full.location
        let end = NSMaxRange(full)
        while i <= end - openLen {
            if occupied.isOccupied(i) {
                i += 1
                continue
            }
            if !match(ns, at: i, literal: openNS) {
                i += 1
                continue
            }
            var j = i + openLen
            var found = false
            while j <= end - closeLen {
                if escape, ns.character(at: j) == 0x5C, j + 1 < end {
                    j += 2
                    continue
                }
                if !multiline, isNewline(ns.character(at: j)) {
                    break
                }
                if match(ns, at: j, literal: closeNS) {
                    let range = NSRange(location: i, length: (j + closeLen) - i)
                    if !occupied.overlaps(range) {
                        occupied.mark(range)
                        tokens.append(SyntaxToken(kind: kind, range: range))
                    }
                    i = j + closeLen
                    found = true
                    break
                }
                j += 1
            }
            if !found {
                // Unclosed: consume to EOL or EOF
                var k = i + openLen
                while k < end {
                    if !multiline, isNewline(ns.character(at: k)) { break }
                    k += 1
                }
                let range = NSRange(location: i, length: k - i)
                if !occupied.overlaps(range) {
                    occupied.mark(range)
                    tokens.append(SyntaxToken(kind: kind, range: range))
                }
                i = k
            }
        }
    }

    private static func scanLineComment(
        ns: NSString,
        full: NSRange,
        marker: String,
        occupied: inout OccupancyMap,
        tokens: inout [SyntaxToken]
    ) {
        let markerNS = marker as NSString
        let markerLen = markerNS.length
        guard markerLen > 0 else { return }
        var i = full.location
        let end = NSMaxRange(full)
        while i <= end - markerLen {
            if occupied.isOccupied(i) {
                i += 1
                continue
            }
            if match(ns, at: i, literal: markerNS) {
                var j = i + markerLen
                while j < end, !isNewline(ns.character(at: j)) {
                    j += 1
                }
                let range = NSRange(location: i, length: j - i)
                if !occupied.overlaps(range) {
                    occupied.mark(range)
                    tokens.append(SyntaxToken(kind: .comment, range: range))
                }
                i = j
            } else {
                i += 1
            }
        }
    }

    private static func applyPattern(
        _ pattern: String,
        kind: SyntaxTokenKind,
        options: NSRegularExpression.Options,
        ns: NSString,
        full: NSRange,
        occupied: inout OccupancyMap,
        tokens: inout [SyntaxToken]
    ) {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            return
        }
        let matches = regex.matches(in: ns as String, options: [], range: full)
        for match in matches {
            let range = match.range
            guard range.location != NSNotFound, range.length > 0 else { continue }
            guard NSMaxRange(range) <= full.length else { continue }
            if occupied.overlaps(range) { continue }
            occupied.mark(range)
            tokens.append(SyntaxToken(kind: kind, range: range))
        }
    }

    private static func refinePropertyStrings(ns: NSString, tokens: inout [SyntaxToken]) {
        let length = ns.length
        for index in tokens.indices {
            guard tokens[index].kind == .string else { continue }
            let end = NSMaxRange(tokens[index].range)
            var j = end
            while j < length {
                let ch = ns.character(at: j)
                if ch == 0x20 || ch == 0x09 || ch == 0x0A || ch == 0x0D {
                    j += 1
                    continue
                }
                if ch == 0x3A { // :
                    tokens[index] = SyntaxToken(kind: .property, range: tokens[index].range)
                }
                break
            }
        }
    }

    /// Split double-quoted shell strings so `$VAR` / `${VAR}` become `.variable` spans.
    private static func refineShellStringVariables(ns: NSString, tokens: inout [SyntaxToken]) {
        var additions: [SyntaxToken] = []
        var replacements: [(Int, [SyntaxToken])] = []

        for (index, token) in tokens.enumerated() {
            guard token.kind == .string, token.range.length >= 2 else { continue }
            let start = token.range.location
            let end = NSMaxRange(token.range)
            guard ns.character(at: start) == 0x22 else { continue } // "

            var pieces: [SyntaxToken] = []
            var cursor = start
            var i = start + 1
            while i < end - 1 {
                if ns.character(at: i) == 0x5C { // backslash escape
                    i += 2
                    continue
                }
                guard ns.character(at: i) == 0x24 else { // $
                    i += 1
                    continue
                }
                if let varRange = matchShellVariable(ns, from: i, until: end - 1) {
                    if varRange.location > cursor {
                        pieces.append(
                            SyntaxToken(
                                kind: .string,
                                range: NSRange(location: cursor, length: varRange.location - cursor)
                            )
                        )
                    }
                    pieces.append(SyntaxToken(kind: .variable, range: varRange))
                    cursor = NSMaxRange(varRange)
                    i = cursor
                    continue
                }
                i += 1
            }
            if pieces.isEmpty { continue }
            if cursor < end {
                pieces.append(SyntaxToken(kind: .string, range: NSRange(location: cursor, length: end - cursor)))
            }
            replacements.append((index, pieces))
            additions.append(contentsOf: pieces)
        }

        guard !replacements.isEmpty else { return }
        // Remove original string tokens (highest index first) and append splits.
        for (index, _) in replacements.sorted(by: { $0.0 > $1.0 }) {
            tokens.remove(at: index)
        }
        tokens.append(contentsOf: additions)
    }

    private static func matchShellVariable(_ ns: NSString, from index: Int, until limit: Int) -> NSRange? {
        guard index < limit, ns.character(at: index) == 0x24 else { return nil }
        var i = index + 1
        guard i < limit else { return nil }
        let next = ns.character(at: i)
        if next == 0x7B { // {
            i += 1
            let nameStart = i
            while i < limit {
                let ch = ns.character(at: i)
                if ch == 0x7D { // }
                    guard i > nameStart else { return nil }
                    return NSRange(location: index, length: (i + 1) - index)
                }
                if !isIdentContinue(ch) { return nil }
                i += 1
            }
            return nil
        }
        if isIdentStart(next) {
            i += 1
            while i < limit, isIdentContinue(ns.character(at: i)) {
                i += 1
            }
            return NSRange(location: index, length: i - index)
        }
        // Specials: $1, $?, $#, $@, $*, $$, $!
        if (next >= 0x30 && next <= 0x39) || next == 0x3F || next == 0x23
            || next == 0x40 || next == 0x2A || next == 0x24 || next == 0x21 {
            return NSRange(location: index, length: 2)
        }
        return nil
    }

    // MARK: - Merge / helpers

    private static func mergeNonOverlapping(_ tokens: [SyntaxToken], length: Int) -> [SyntaxToken] {
        var result: [SyntaxToken] = []
        var cursor = 0
        for token in tokens {
            guard token.range.location != NSNotFound,
                  token.range.location >= 0,
                  NSMaxRange(token.range) <= length,
                  token.range.length > 0 else { continue }
            if token.range.location < cursor {
                // Overlap with previous — skip (earlier / longer already preferred by sort)
                continue
            }
            result.append(token)
            cursor = NSMaxRange(token.range)
        }
        return result
    }

    private static func match(_ ns: NSString, at index: Int, literal: NSString) -> Bool {
        let len = literal.length
        guard index + len <= ns.length else { return false }
        for offset in 0..<len where ns.character(at: index + offset) != literal.character(at: offset) {
            return false
        }
        return true
    }

    private static func isNewline(_ ch: unichar) -> Bool {
        ch == 0x0A || ch == 0x0D
    }

    private static func isIdentStart(_ ch: unichar) -> Bool {
        (ch >= 0x41 && ch <= 0x5A) // A-Z
            || (ch >= 0x61 && ch <= 0x7A) // a-z
            || ch == 0x5F // _
            || ch == 0x24 // $
    }

    private static func isIdentContinue(_ ch: unichar) -> Bool {
        isIdentStart(ch) || (ch >= 0x30 && ch <= 0x39) // 0-9
    }
}

// MARK: - Occupancy

/// Compact bitset marking UTF-16 positions already claimed by a higher-precedence token.
private struct OccupancyMap {
    private var bits: [UInt64]
    private let length: Int

    init(length: Int) {
        self.length = length
        bits = Array(repeating: 0, count: (length + 63) / 64)
    }

    func isOccupied(_ index: Int) -> Bool {
        guard index >= 0, index < length else { return true }
        let word = index >> 6
        let bit = index & 63
        return (bits[word] & (UInt64(1) << UInt64(bit))) != 0
    }

    func overlaps(_ range: NSRange) -> Bool {
        let end = NSMaxRange(range)
        guard range.location >= 0, end <= length else { return true }
        var i = range.location
        while i < end {
            if isOccupied(i) { return true }
            i += 1
        }
        return false
    }

    mutating func mark(_ range: NSRange) {
        let end = min(NSMaxRange(range), length)
        var i = max(range.location, 0)
        while i < end {
            let word = i >> 6
            let bit = i & 63
            bits[word] |= (UInt64(1) << UInt64(bit))
            i += 1
        }
    }
}
