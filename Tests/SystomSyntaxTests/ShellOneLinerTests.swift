import XCTest
@testable import SystomSyntax

final class ShellOneLinerTests: XCTestCase {
    func testNodeEvalSingleQuoted() {
        let text = #"node -e 'let s="";process.stdin.setEncoding("utf8");'"#
        let parsed = ShellOneLiner.parse(text)
        XCTAssertNotNil(parsed)
        guard let parsed else { return }
        XCTAssertEqual(parsed.interpreter, "node")
        XCTAssertEqual(parsed.flag, "-e")
        XCTAssertEqual(parsed.quoteChar, "'")
        XCTAssertEqual(parsed.embeddedLanguage, .javascript)
        XCTAssertEqual(parsed.body, #"let s="";process.stdin.setEncoding("utf8");"#)
        XCTAssertEqual(
            (text as NSString).substring(with: parsed.bodyRange),
            parsed.body
        )
    }

    func testExactSnippetFromSpec() {
        let text = "node -e '"
            + #"let s="";process.stdin.setEncoding("utf8");"#
            + #"process.stdin.on("data",d=>s+=d);"#
            + #"process.stdin.on("end",()=>console.log(JSON.stringify(JSON.parse(s),null,2)))"#
            + "'"
        let parsed = ShellOneLiner.parse(text)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.embeddedLanguage, .javascript)
        XCTAssertTrue(parsed?.body.contains("process.stdin.setEncoding") == true)
    }

    func testPythonOneLiner() {
        let text = #"python3 -c 'import json, sys; print(json.dumps(json.load(sys.stdin), indent=2))'"#
        let parsed = ShellOneLiner.parse(text)
        XCTAssertEqual(parsed?.interpreter, "python3")
        XCTAssertEqual(parsed?.flag, "-c")
        XCTAssertEqual(parsed?.embeddedLanguage, .python)
        XCTAssertTrue(parsed?.body.contains("json.dumps") == true)
    }

    func testBashOneLiner() {
        let text = #"bash -c 'for f in *.txt; do echo "$f"; done'"#
        let parsed = ShellOneLiner.parse(text)
        XCTAssertEqual(parsed?.interpreter, "bash")
        XCTAssertEqual(parsed?.flag, "-c")
        XCTAssertEqual(parsed?.embeddedLanguage, .shell)
        XCTAssertTrue(parsed?.body.contains("for f in") == true)
    }

    func testDoubleQuotedBody() {
        let text = #"node -e "console.log(\"hi\")""#
        let parsed = ShellOneLiner.parse(text)
        XCTAssertEqual(parsed?.quoteChar, "\"")
        XCTAssertEqual(parsed?.body, #"console.log(\"hi\")"#)
    }

    func testJqFilter() {
        let text = #"jq '.items[] | .name'"#
        let parsed = ShellOneLiner.parse(text)
        XCTAssertEqual(parsed?.interpreter, "jq")
        XCTAssertEqual(parsed?.flag, "")
        XCTAssertEqual(parsed?.embeddedLanguage, .json)
    }

    func testEmbeddedHighlightingUsesInnerLanguage() {
        let text = #"node -e 'const x = 1; // comment'"#
        let tokens = SyntaxTokenizer.tokenize(text, language: .shell)
        guard let oneLiner = ShellOneLiner.parse(text) else {
            return XCTFail("expected one-liner")
        }

        let bodyTokens = tokens.filter {
            $0.range.location >= oneLiner.bodyRange.location
                && NSMaxRange($0.range) <= NSMaxRange(oneLiner.bodyRange)
        }
        XCTAssertTrue(bodyTokens.contains(where: { $0.kind == .keyword }), "expected JS keyword in body")
        XCTAssertTrue(bodyTokens.contains(where: { $0.kind == .comment }), "expected JS comment in body")

        // Outer shell should still color the interpreter somehow (keyword/type/plain spans exist before body)
        let prefixTokens = tokens.filter { NSMaxRange($0.range) <= oneLiner.bodyRange.location }
        XCTAssertFalse(prefixTokens.isEmpty)
    }

    func testNonOneLinerReturnsNil() {
        XCTAssertNil(ShellOneLiner.parse("echo hello"))
        XCTAssertNil(ShellOneLiner.parse("node script.js"))
    }
}
