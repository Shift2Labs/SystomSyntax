import Foundation

/// Built-in languages supported by SystomSyntax.
public enum SyntaxLanguage: String, CaseIterable, Identifiable, Hashable, Codable, Sendable {
    case plainText
    case json
    case xml
    case yaml
    case toml
    case ini
    case javascript
    case typescript
    case swift
    case python
    case shell
    case sql
    case go
    case rust
    case cFamily
    case css
    case hcl
    case dockerfile
    case markdown

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .plainText: return "Plain Text"
        case .json: return "JSON"
        case .xml: return "XML / HTML"
        case .yaml: return "YAML"
        case .toml: return "TOML"
        case .ini: return "INI / Env"
        case .javascript: return "JavaScript"
        case .typescript: return "TypeScript"
        case .swift: return "Swift"
        case .python: return "Python"
        case .shell: return "Shell"
        case .sql: return "SQL"
        case .go: return "Go"
        case .rust: return "Rust"
        case .cFamily: return "C / C++ / ObjC"
        case .css: return "CSS / SCSS"
        case .hcl: return "HCL / Terraform"
        case .dockerfile: return "Dockerfile"
        case .markdown: return "Markdown"
        }
    }

    /// Lowercase file extensions associated with this language (no leading dot).
    public var fileExtensions: [String] {
        switch self {
        case .plainText: return ["txt", "text", "log"]
        case .json: return ["json", "json5", "jsonc", "geojson"]
        case .xml: return ["xml", "html", "htm", "xhtml", "svg", "plist", "xsd", "xsl", "xslt"]
        case .yaml: return ["yaml", "yml"]
        case .toml: return ["toml"]
        case .ini: return ["ini", "cfg", "conf", "env", "properties"]
        case .javascript: return ["js", "mjs", "cjs", "jsx"]
        case .typescript: return ["ts", "tsx", "mts", "cts"]
        case .swift: return ["swift"]
        case .python: return ["py", "pyw", "pyi"]
        case .shell: return ["sh", "bash", "zsh", "ksh", "fish", "command"]
        case .sql: return ["sql"]
        case .go: return ["go"]
        case .rust: return ["rs"]
        case .cFamily: return ["c", "h", "cpp", "cc", "cxx", "hpp", "hh", "m", "mm"]
        case .css: return ["css", "scss", "sass", "less"]
        case .hcl: return ["hcl", "tf", "tfvars"]
        case .dockerfile: return ["dockerfile"]
        case .markdown: return ["md", "markdown", "mdown", "mkd"]
        }
    }

    /// Exact filenames (case-insensitive) associated with this language.
    public var fileNames: [String] {
        switch self {
        case .dockerfile: return ["Dockerfile", "Containerfile"]
        case .ini: return [".env", ".env.local", ".env.development", ".env.production", ".env.test"]
        case .shell: return [
            ".bashrc", ".bash_profile", ".zshrc", ".zprofile", ".profile",
            "Makefile", "makefile", "GNUmakefile"
        ]
        case .toml: return ["Cargo.toml", "pyproject.toml", "Pipfile"]
        case .plainText, .json, .xml, .yaml, .javascript, .typescript, .swift,
             .python, .sql, .go, .rust, .cFamily, .css, .hcl, .markdown:
            return []
        }
    }

    // MARK: - Detection

    /// Detect a language from a filename (exact names + case-insensitive extensions).
    public static func detect(fileName: String) -> SyntaxLanguage? {
        let base = (fileName as NSString).lastPathComponent
        let lowerBase = base.lowercased()

        if lowerBase == "dockerfile" || lowerBase.hasPrefix("dockerfile.")
            || lowerBase == "containerfile" {
            return .dockerfile
        }

        for language in SyntaxLanguage.allCases where language != .plainText {
            for name in language.fileNames {
                if (name as NSString).lastPathComponent.lowercased() == lowerBase {
                    return language
                }
            }
        }

        // Dotfiles like `.env`, `.zshrc` have an empty pathExtension.
        if lowerBase.hasPrefix(".") {
            let withoutDot = String(lowerBase.dropFirst())
            if withoutDot == "env" || withoutDot.hasPrefix("env.") {
                return .ini
            }
            if ["bashrc", "bash_profile", "zshrc", "zprofile", "profile"].contains(withoutDot) {
                return .shell
            }
        }

        let ext = (base as NSString).pathExtension.lowercased()
        guard !ext.isEmpty else {
            if ["makefile", "gnumakefile"].contains(lowerBase) {
                return .shell
            }
            return nil
        }

        for language in SyntaxLanguage.allCases where language != .plainText {
            if language.fileExtensions.contains(ext) {
                return language
            }
        }
        return nil
    }

    /// Lightweight content heuristics (shebangs, JSON/XML shape, SQL, YAML, shell one-liners).
    public static func detect(content: String) -> SyntaxLanguage? {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let fromShebang = detectShebang(trimmed) {
            return fromShebang
        }

        if ShellOneLiner.parse(trimmed) != nil {
            return .shell
        }

        let detectors: [(String) -> SyntaxLanguage?] = [
            { looksLikeJSON($0) ? .json : nil },
            { looksLikeXML($0) ? .xml : nil },
            { looksLikeSQL($0) ? .sql : nil },
            { looksLikeTOML($0) ? .toml : nil },
            { looksLikeDockerfile($0) ? .dockerfile : nil },
            { looksLikeHCL($0) ? .hcl : nil },
            { looksLikeYAML($0) ? .yaml : nil },
            { looksLikeMarkdown($0) ? .markdown : nil },
            { looksLikeCSS($0) ? .css : nil },
            { looksLikeINI($0) ? .ini : nil }
        ]
        for detector in detectors {
            if let language = detector(trimmed) {
                return language
            }
        }
        return nil
    }

    /// Filename first, then content heuristic, falling back to `.plainText`.
    public static func detect(fileName: String?, content: String?) -> SyntaxLanguage {
        if let fileName, let language = detect(fileName: fileName) {
            return language
        }
        if let content, let language = detect(content: content) {
            return language
        }
        return .plainText
    }

    // MARK: - Heuristics

    private static func detectShebang(_ text: String) -> SyntaxLanguage? {
        guard text.hasPrefix("#!") else { return nil }
        let firstLine = text.prefix(while: { !$0.isNewline }).lowercased()
        if firstLine.contains("python") { return .python }
        if firstLine.contains("node") { return .javascript }
        if firstLine.contains("swift") { return .swift }
        if firstLine.contains("ruby") { return .shell } // rare; keep shell for wrappers
        if firstLine.contains("bash") || firstLine.contains("zsh")
            || firstLine.contains("/sh") || firstLine.hasSuffix(" sh")
            || firstLine.contains("env sh") {
            return .shell
        }
        return .shell
    }

    private static func looksLikeJSON(_ text: String) -> Bool {
        let first = text.first
        guard first == "{" || first == "[" else { return false }
        guard let data = text.data(using: .utf8) else { return false }
        return (try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])) != nil
    }

    private static func looksLikeXML(_ text: String) -> Bool {
        let lower = text.lowercased()
        if lower.hasPrefix("<?xml") || lower.hasPrefix("<!doctype") || lower.hasPrefix("<html")
            || lower.hasPrefix("<svg") {
            return true
        }
        guard text.hasPrefix("<"), text.contains(">") else { return false }
        return text.range(of: #"<[A-Za-z_:][\w.\-:]*[\s>/]"#, options: .regularExpression) != nil
    }

    private static func looksLikeSQL(_ text: String) -> Bool {
        let upper = text.uppercased()
        let prefixes = [
            "SELECT ", "INSERT ", "UPDATE ", "DELETE ", "CREATE ", "ALTER ",
            "DROP ", "WITH ", "REPLACE ", "TRUNCATE ", "EXPLAIN "
        ]
        return prefixes.contains(where: { upper.hasPrefix($0) })
    }

    private static func looksLikeYAML(_ text: String) -> Bool {
        if text.hasPrefix("---") { return true }
        let lines = text.split(whereSeparator: \.isNewline).prefix(16).map(String.init)
        guard lines.count >= 2 else { return false }
        let keyValue = lines.filter {
            $0.range(of: #"^\s*[\w.-]+\s*:\s*.+$"#, options: .regularExpression) != nil
        }
        return keyValue.count >= 2 && !looksLikeJSON(text)
    }

    private static func looksLikeTOML(_ text: String) -> Bool {
        let lines = text.split(whereSeparator: \.isNewline).prefix(20).map(String.init)
        let hasSection = lines.contains {
            $0.range(of: #"^\[[\w.-]+\]\s*$"#, options: .regularExpression) != nil
        }
        let hasAssignment = lines.contains {
            $0.range(of: #"^\s*[\w.-]+\s*="#, options: .regularExpression) != nil
        }
        return hasSection && hasAssignment
    }

    private static func looksLikeDockerfile(_ text: String) -> Bool {
        let lines = text.split(whereSeparator: \.isNewline).prefix(20).map {
            $0.trimmingCharacters(in: .whitespaces)
        }
        let instructions: Set<String> = [
            "FROM", "RUN", "CMD", "LABEL", "EXPOSE", "ENV", "ADD", "COPY",
            "ENTRYPOINT", "VOLUME", "USER", "WORKDIR", "ARG", "ONBUILD",
            "STOPSIGNAL", "HEALTHCHECK", "SHELL"
        ]
        let hits = lines.filter { line in
            guard let first = line.split(separator: " ").first else { return false }
            return instructions.contains(String(first).uppercased())
        }
        return hits.count >= 2
    }

    private static func looksLikeHCL(_ text: String) -> Bool {
        let pattern = #"^\s*(resource|provider|variable|output|module|data|locals|terraform)\s+\""#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines]) else {
            return false
        }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return regex.firstMatch(in: text, options: [], range: range) != nil
    }

    private static func looksLikeMarkdown(_ text: String) -> Bool {
        let lines = text.split(whereSeparator: \.isNewline).prefix(40).map(String.init)
        for line in lines {
            if line.hasPrefix("# ") || line.hasPrefix("## ") || line.hasPrefix("```") {
                return true
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("> ") {
                return true
            }
        }
        return text.contains("](")
    }

    private static func looksLikeCSS(_ text: String) -> Bool {
        text.range(of: #"[.#]?[\w-]+\s*\{[^}]*:([^;]+;)"#, options: .regularExpression) != nil
            || text.contains("@media") || text.contains("@keyframes")
    }

    private static func looksLikeINI(_ text: String) -> Bool {
        let lines = text.split(whereSeparator: \.isNewline).prefix(20).map(String.init)
        let hasSection = lines.contains {
            $0.range(of: #"^\[[^\]]+\]\s*$"#, options: .regularExpression) != nil
        }
        let hasKV = lines.contains {
            $0.range(of: #"^\s*[\w.-]+\s*="#, options: .regularExpression) != nil
        }
        return hasSection && hasKV && !looksLikeTOML(text)
    }
}
