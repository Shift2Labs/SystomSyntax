# SystomSyntax

**v1.0.0** — Lightweight, zero-dependency native Swift syntax highlighting shared across the Systom macOS suite (`Systom.IO`, `Systom.Text`).

- Pure Swift (`Foundation` + optional `AppKit`)
- Declarative language definitions (~15–25 lines of rules per language)
- Single-pass tokenization with comment/string precedence (no keyword bleed)
- UTF-16 `NSRange` tokens ready for `NSAttributedString` / `NSTextStorage`
- Shell one-liner detection with embedded-language highlighting (`node -e '…'`, `python3 -c '…'`, …)

## Requirements

- macOS 13+
- Swift 5.9+

## Installation (SwiftPM)

```swift
dependencies: [
    .package(url: "https://github.com/Shift2Labs/SystomSyntax.git", from: "1.0.0")
]
```

```swift
import SystomSyntax
```

You can also compile the files under `Sources/SystomSyntax/` directly with `swiftc` — there are no internal module hacks.

## Quick start

```swift
import AppKit
import SystomSyntax

let source = #"const answer = 42; // done"#
let language = SyntaxLanguage.detect(fileName: "app.js", content: source) // .javascript
let font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)

let highlighted = SyntaxHighlighter.highlight(
    source,
    language: language,
    font: font
)

// Live editing
SyntaxHighlighter.apply(textStorage, language: language, font: font)
```

### Auto-detect

```swift
SyntaxLanguage.detect(fileName: "main.swift")           // .swift?
SyntaxLanguage.detect(content: "SELECT 1")              // .sql?
SyntaxLanguage.detect(fileName: nil, content: "hello")  // .plainText
```

### Shell one-liners

```swift
let line = #"node -e 'let s="";process.stdin.setEncoding("utf8");'"#
if let oneLiner = ShellOneLiner.parse(line) {
    print(oneLiner.embeddedLanguage) // .javascript
}
// Tokenizing as .shell also highlights the quoted body as JavaScript.
let tokens = SyntaxTokenizer.tokenize(line, language: .shell)
```

## Supported languages

| Language | `SyntaxLanguage` | Extensions / names |
|---|---|---|
| Plain Text | `.plainText` | `txt`, `log` |
| JSON / JSON5 / JSONC | `.json` | `json`, `json5`, `jsonc` |
| XML / HTML / SVG / plist | `.xml` | `xml`, `html`, `svg`, `plist` |
| YAML | `.yaml` | `yaml`, `yml` |
| TOML | `.toml` | `toml` |
| INI / `.env` / properties | `.ini` | `ini`, `env`, `properties`, `.env` |
| JavaScript / Node | `.javascript` | `js`, `mjs`, `cjs`, `jsx` |
| TypeScript / TSX | `.typescript` | `ts`, `tsx` |
| Swift | `.swift` | `swift` |
| Python | `.python` | `py` |
| Shell / Bash / Zsh | `.shell` | `sh`, `bash`, `zsh`, `.zshrc` |
| SQL | `.sql` | `sql` |
| Go | `.go` | `go` |
| Rust | `.rust` | `rs` |
| C / C++ / Objective-C | `.cFamily` | `c`, `h`, `cpp`, `m`, `mm` |
| CSS / SCSS | `.css` | `css`, `scss` |
| HCL / Terraform | `.hcl` | `hcl`, `tf`, `tfvars` |
| Dockerfile | `.dockerfile` | `Dockerfile` |
| Markdown | `.markdown` | `md`, `markdown` |

## Public API surface

- `SyntaxLanguage` — identity, extensions, filename + content detection
- `ShellOneLiner` — parse embedded eval one-liners
- `SyntaxToken` / `SyntaxTokenKind` / `SyntaxTokenizer` — UTF-16 token engine
- `SyntaxTheme` / `SyntaxHighlighter` — AppKit rendering (`#if canImport(AppKit)`)

`SyntaxHighlighter` skips tokenization above `maxLength` (default **250,000** UTF-16 units) so huge files stay responsive.

## Development

```bash
swift test
swiftlint lint --strict
```

CI runs on `macos-15`: `swift test`, SwiftLint, and Gitleaks.

## License

Copyright © Shift 2 Labs. All rights reserved.
