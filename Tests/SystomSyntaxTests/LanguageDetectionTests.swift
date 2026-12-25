import XCTest
@testable import SystomSyntax

final class LanguageDetectionTests: XCTestCase {
    func testAllLanguagesHaveMetadata() {
        for language in SyntaxLanguage.allCases {
            XCTAssertFalse(language.id.isEmpty)
            XCTAssertFalse(language.displayName.isEmpty)
            XCTAssertEqual(language.id, language.rawValue)
        }
        XCTAssertGreaterThanOrEqual(SyntaxLanguage.allCases.count, 18)
    }

    func testFilenameExtensions() {
        let cases: [(String, SyntaxLanguage)] = [
            ("data.json", .json),
            ("data.JSON5", .json),
            ("notes.jsonc", .json),
            ("page.html", .xml),
            ("icon.svg", .xml),
            ("Info.plist", .xml),
            ("config.yaml", .yaml),
            ("config.yml", .yaml),
            ("Cargo.toml", .toml),
            (".env", .ini),
            ("app.properties", .ini),
            ("main.js", .javascript),
            ("mod.mjs", .javascript),
            ("lib.cjs", .javascript),
            ("app.tsx", .typescript),
            ("View.swift", .swift),
            ("script.py", .python),
            ("run.sh", .shell),
            ("setup.bash", .shell),
            ("rc.zsh", .shell),
            ("query.sql", .sql),
            ("main.go", .go),
            ("lib.rs", .rust),
            ("main.c", .cFamily),
            ("App.mm", .cFamily),
            ("styles.css", .css),
            ("theme.scss", .css),
            ("main.tf", .hcl),
            ("vars.tfvars", .hcl),
            ("Dockerfile", .dockerfile),
            ("readme.md", .markdown)
        ]
        for (name, expected) in cases {
            XCTAssertEqual(
                SyntaxLanguage.detect(fileName: name),
                expected,
                "Failed for \(name)"
            )
        }
    }

    func testExactFilenames() {
        XCTAssertEqual(SyntaxLanguage.detect(fileName: "Dockerfile"), .dockerfile)
        XCTAssertEqual(SyntaxLanguage.detect(fileName: "dockerfile"), .dockerfile)
        XCTAssertEqual(SyntaxLanguage.detect(fileName: ".zshrc"), .shell)
        XCTAssertEqual(SyntaxLanguage.detect(fileName: "Makefile"), .shell)
        XCTAssertEqual(SyntaxLanguage.detect(fileName: ".env.local"), .ini)
    }

    func testContentHeuristics() {
        XCTAssertEqual(SyntaxLanguage.detect(content: #"{"a":1}"#), .json)
        XCTAssertEqual(SyntaxLanguage.detect(content: "[1, 2, 3]"), .json)
        XCTAssertEqual(SyntaxLanguage.detect(content: "<?xml version=\"1.0\"?><root/>"), .xml)
        XCTAssertEqual(SyntaxLanguage.detect(content: "<!DOCTYPE html><html></html>"), .xml)
        XCTAssertEqual(SyntaxLanguage.detect(content: "SELECT id FROM users WHERE active = 1"), .sql)
        XCTAssertEqual(
            SyntaxLanguage.detect(content: "name: Alice\nage: 30\nactive: true"),
            .yaml
        )
        XCTAssertEqual(
            SyntaxLanguage.detect(content: "[package]\nname = \"demo\"\nversion = \"1.0.0\""),
            .toml
        )
        XCTAssertEqual(
            SyntaxLanguage.detect(content: "FROM ubuntu:22.04\nRUN apt-get update"),
            .dockerfile
        )
        XCTAssertEqual(
            SyntaxLanguage.detect(content: "resource \"aws_instance\" \"web\" {\n  ami = \"ami-1\"\n}"),
            .hcl
        )
        XCTAssertEqual(SyntaxLanguage.detect(content: "# Title\n\nHello **world**"), .markdown)
        XCTAssertEqual(SyntaxLanguage.detect(content: "#!/usr/bin/env python3\nprint(1)"), .python)
        XCTAssertEqual(SyntaxLanguage.detect(content: "#!/bin/bash\necho hi"), .shell)
        XCTAssertEqual(
            SyntaxLanguage.detect(content: #"node -e 'console.log(1)'"#),
            .shell
        )
    }

    func testCombinedDetectionFallback() {
        XCTAssertEqual(SyntaxLanguage.detect(fileName: "x.json", content: nil), .json)
        XCTAssertEqual(SyntaxLanguage.detect(fileName: nil, content: #"{"a":1}"#), .json)
        XCTAssertEqual(SyntaxLanguage.detect(fileName: nil, content: nil), .plainText)
        XCTAssertEqual(SyntaxLanguage.detect(fileName: "notes", content: "hello"), .plainText)
    }

    func testCodableRoundTrip() throws {
        let encoded = try JSONEncoder().encode(SyntaxLanguage.swift)
        let decoded = try JSONDecoder().decode(SyntaxLanguage.self, from: encoded)
        XCTAssertEqual(decoded, .swift)
    }
}
