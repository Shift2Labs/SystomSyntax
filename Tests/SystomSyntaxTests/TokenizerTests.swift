import XCTest
@testable import SystomSyntax

final class TokenizerTests: XCTestCase {
    func testCommentsAndStringsSuppressKeywords() {
        let js = """
        // function should not be a keyword
        const msg = "return true";
        function ok() { return 1; }
        """
        let tokens = SyntaxTokenizer.tokenize(js, language: .javascript)
        assertNoKeywordInside(tokens, text: js, ofKinds: [.comment, .string])

        let comment = tokens.first { $0.kind == .comment }
        XCTAssertNotNil(comment)
        let string = tokens.first { $0.kind == .string }
        XCTAssertNotNil(string)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .keyword }))
    }

    func testJSONTokens() {
        let text = #"{"name": "Ada", "count": 42, "ok": true, "n": null} // trailing"#
        let tokens = SyntaxTokenizer.tokenize(text, language: .json)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .property }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .number }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .boolean }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .comment }))
    }

    func testXMLTokens() {
        let text = #"<!-- note --><item id="1">hi</item>"#
        let tokens = SyntaxTokenizer.tokenize(text, language: .xml)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .comment }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .tag }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .property }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
    }

    func testYAMLTokens() {
        let text = """
        # config
        name: "Ada"
        count: 3
        enabled: true
        ref: *anchor
        """
        let tokens = SyntaxTokenizer.tokenize(text, language: .yaml)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .comment }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .property }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .number }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .boolean }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .variable }))
    }

    func testTOMLTokens() {
        let text = """
        [package]
        name = "demo"
        version = "1.0.0"
        count = 2
        ok = true
        """
        let tokens = SyntaxTokenizer.tokenize(text, language: .toml)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .tag }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .property }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .number }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .boolean }))
    }

    func testSwiftTokens() {
        let text = """
        @main
        struct App {
            let value: Int = 42 // answer
            func run() -> String { "hi" }
        }
        """
        let tokens = SyntaxTokenizer.tokenize(text, language: .swift)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .variable })) // @main
        XCTAssertTrue(tokens.contains(where: { $0.kind == .keyword }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .type }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .number }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .comment }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
        assertNoKeywordInside(tokens, text: text, ofKinds: [.comment, .string])
    }

    func testPythonTokens() {
        let text = """
        @decorator
        def greet(name: str) -> None:
            # hello
            return f"hi"
        """
        let tokens = SyntaxTokenizer.tokenize(text, language: .python)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .variable }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .keyword }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .comment }))
        // f"hi" may tokenize as identifier + string depending on scanner; ensure string exists
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
    }

    func testShellTokens() {
        // Keep flags/vars outside the `#` comment and prefer unquoted `$HOME`
        // so variable/property tokens are not swallowed by string/comment spans.
        let text = #"echo $HOME; ls --all -la  # done"#
        let tokens = SyntaxTokenizer.tokenize(text, language: .shell)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .variable }), "expected $HOME variable")
        XCTAssertTrue(tokens.contains(where: { $0.kind == .comment }), "expected # comment")
        XCTAssertTrue(tokens.contains(where: { $0.kind == .property }), "expected --all/-la flags")
    }

    func testShellVariablesInsideDoubleQuotes() {
        let text = #"echo "$HOME/bin""#
        let tokens = SyntaxTokenizer.tokenize(text, language: .shell)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .variable }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
    }

    func testSQLCaseInsensitiveKeywords() {
        let text = "select id from users where active = true -- note"
        let tokens = SyntaxTokenizer.tokenize(text, language: .sql)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .keyword }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .comment }))
        assertNoKeywordInside(tokens, text: text, ofKinds: [.comment, .string])
    }

    func testMarkdownTokens() {
        let text = """
        # Heading
        **bold** and `code`
        > quote
        [link](https://example.com)
        ```
        block
        ```
        """
        let tokens = SyntaxTokenizer.tokenize(text, language: .markdown)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .tag }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .keyword }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .comment }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .property }))
    }

    func testUnicodeEmojiNSRangeSafety() {
        let text = "let 🐶 = \"hello 🌍\"; // 🙂 ok"
        let tokens = SyntaxTokenizer.tokenize(text, language: .swift)
        let utf16Length = (text as NSString).length
        for token in tokens {
            XCTAssertGreaterThanOrEqual(token.range.location, 0)
            XCTAssertGreaterThan(token.range.length, 0)
            XCTAssertLessThanOrEqual(NSMaxRange(token.range), utf16Length)
            // Touching the substring must not trap
            _ = (text as NSString).substring(with: token.range)
        }
    }

    func testTokensAreNonOverlapping() {
        let text = #"const x = 1; /* block */ let y = "str"; // end"#
        let tokens = SyntaxTokenizer.tokenize(text, language: .javascript)
        var cursor = 0
        for token in tokens {
            XCTAssertGreaterThanOrEqual(token.range.location, cursor)
            cursor = NSMaxRange(token.range)
        }
    }

    func testPlainTextSingleToken() {
        let text = "just some text"
        let tokens = SyntaxTokenizer.tokenize(text, language: .plainText)
        XCTAssertEqual(tokens.count, 1)
        XCTAssertEqual(tokens[0].kind, .plain)
        XCTAssertEqual(tokens[0].range.length, (text as NSString).length)
    }

    func testRustMacrosAndLifetimes() {
        let text = #"println!("hi"); fn foo<'a>(x: &'a str) {}"#
        let tokens = SyntaxTokenizer.tokenize(text, language: .rust)
        XCTAssertTrue(tokens.contains(where: { $0.kind == .variable }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .keyword }))
        XCTAssertTrue(tokens.contains(where: { $0.kind == .string }))
    }

    // MARK: - Helpers

    private func assertNoKeywordInside(
        _ tokens: [SyntaxToken],
        text: String,
        ofKinds protected: Set<SyntaxTokenKind>
    ) {
        let protectedRanges = tokens.filter { protected.contains($0.kind) }.map(\.range)
        for token in tokens where token.kind == .keyword {
            for range in protectedRanges {
                let overlap = NSIntersectionRange(token.range, range)
                XCTAssertEqual(
                    overlap.length,
                    0,
                    "keyword overlapped protected region in: \(text)"
                )
            }
        }
    }
}
