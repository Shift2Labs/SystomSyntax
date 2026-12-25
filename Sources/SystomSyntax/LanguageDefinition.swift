import Foundation

/// Declarative highlighting rules for a single language (~compact per language).
struct LanguageDefinition: Sendable {
    var caseInsensitive: Bool
    var keywords: Set<String>
    var types: Set<String>
    var booleans: Set<String>
    var lineComment: String?
    var blockComment: (open: String, close: String)?
    var stringRules: [StringRule]
    var numberPattern: String
    var extraPatterns: [ExtraPattern]
    var propertyPattern: String?
    var tagPattern: String?
    var variablePattern: String?
    var operatorPattern: String?
    var punctuationPattern: String?

    struct StringRule: Sendable {
        var open: String
        var close: String
        var escape: Bool
        var multiline: Bool
    }

    struct ExtraPattern: Sendable {
        var pattern: String
        var kind: SyntaxTokenKind
        var options: NSRegularExpression.Options
    }

    static func definition(for language: SyntaxLanguage) -> LanguageDefinition {
        switch language {
        case .plainText: return plainText
        case .json: return json
        case .xml: return xml
        case .yaml: return yaml
        case .toml: return toml
        case .ini: return ini
        case .javascript: return javascript
        case .typescript: return typescript
        case .swift: return swift
        case .python: return python
        case .shell: return shell
        case .sql: return sql
        case .go: return go
        case .rust: return rust
        case .cFamily: return cFamily
        case .css: return css
        case .hcl: return hcl
        case .dockerfile: return dockerfile
        case .markdown: return markdown
        }
    }
}

// MARK: - Built-in definitions

extension LanguageDefinition {
    private static let commonNumber =
        #"\b(?:0[xX][0-9A-Fa-f]+|0[bB][01]+|\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)\b"#

    static let plainText = LanguageDefinition(
        caseInsensitive: false,
        keywords: [],
        types: [],
        booleans: [],
        lineComment: nil,
        blockComment: nil,
        stringRules: [],
        numberPattern: "",
        extraPatterns: [],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: nil,
        punctuationPattern: nil
    )

    static let json = LanguageDefinition(
        caseInsensitive: false,
        keywords: [],
        types: [],
        booleans: ["true", "false"],
        lineComment: "//",
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "\"", close: "\"", escape: true, multiline: false)
        ],
        numberPattern: #"\b-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\b"#,
        extraPatterns: [
            .init(pattern: #"\bnull\b"#, kind: .boolean, options: [])
        ],
        propertyPattern: #""(?:\\.|[^"\\])*"(?=\s*:)"#,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: nil,
        punctuationPattern: #"[{}\[\],:]"#
    )

    static let xml = LanguageDefinition(
        caseInsensitive: false,
        keywords: [],
        types: [],
        booleans: [],
        lineComment: nil,
        blockComment: ("<!--", "-->"),
        stringRules: [
            .init(open: "\"", close: "\"", escape: false, multiline: false),
            .init(open: "'", close: "'", escape: false, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [
            .init(pattern: #"<!\[[\s\S]*?\]>"#, kind: .string, options: []) // CDATA-ish
        ],
        propertyPattern: #"\b[A-Za-z_:][\w.\-:]*\s*(?==)"#,
        tagPattern: #"</?[A-Za-z_:][\w.\-:]*|/?\s*>"#,
        variablePattern: nil,
        operatorPattern: nil,
        punctuationPattern: #"[=]"#
    )

    static let yaml = LanguageDefinition(
        caseInsensitive: false,
        keywords: [],
        types: [],
        booleans: ["true", "false", "True", "False", "TRUE", "FALSE", "yes", "no", "on", "off"],
        lineComment: "#",
        blockComment: nil,
        stringRules: [
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: false, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [
            .init(pattern: #"\bnull\b|\b~\b"#, kind: .boolean, options: [])
        ],
        propertyPattern: #"^\s*[\w.-]+\s*(?=:)"#,
        tagPattern: nil,
        variablePattern: #"[&*][\w-]+"#,
        operatorPattern: #"[|>-]"#,
        punctuationPattern: #"[:\[\]{},]"#
    )

    static let toml = LanguageDefinition(
        caseInsensitive: false,
        keywords: [],
        types: [],
        booleans: ["true", "false"],
        lineComment: "#",
        blockComment: nil,
        stringRules: [
            .init(open: "\"\"\"", close: "\"\"\"", escape: true, multiline: true),
            .init(open: "'''", close: "'''", escape: false, multiline: true),
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: false, multiline: false)
        ],
        numberPattern: #"\b\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})?)?\b|"# + commonNumber,
        extraPatterns: [
            .init(pattern: #"^\s*\[[\w.-]+\]"#, kind: .tag, options: [.anchorsMatchLines])
        ],
        propertyPattern: #"^\s*[\w.-]+\s*(?==)"#,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: nil,
        punctuationPattern: #"[=\[\].,]"#
    )

    static let ini = LanguageDefinition(
        caseInsensitive: false,
        keywords: ["export", "true", "false", "yes", "no"],
        types: [],
        booleans: ["true", "false", "yes", "no"],
        lineComment: "#",
        blockComment: nil,
        stringRules: [
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: false, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [
            .init(pattern: #"^\s*\[[^\]]+\]"#, kind: .tag, options: [.anchorsMatchLines]),
            .init(pattern: #"^\s*[;#].*$"#, kind: .comment, options: [.anchorsMatchLines])
        ],
        propertyPattern: #"^\s*[\w.-]+\s*(?==)"#,
        tagPattern: nil,
        variablePattern: #"\$\{?[\w]+\}?"#,
        operatorPattern: nil,
        punctuationPattern: #"[=]"#
    )

    static let javascript = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "async", "await", "break", "case", "catch", "class", "const", "continue", "debugger",
            "default", "delete", "do", "else", "export", "extends", "finally", "for", "from",
            "function", "if", "import", "in", "instanceof", "let", "new", "of", "return",
            "static", "super", "switch", "this", "throw", "try", "typeof", "var", "void",
            "while", "with", "yield", "of"
        ],
        types: [
            "Array", "Boolean", "Date", "Error", "Function", "JSON", "Map", "Math", "Number",
            "Object", "Promise", "RegExp", "Set", "String", "Symbol", "WeakMap", "WeakSet",
            "console", "process", "window", "document", "globalThis"
        ],
        booleans: ["true", "false", "null", "undefined", "NaN", "Infinity"],
        lineComment: "//",
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "`", close: "`", escape: true, multiline: true),
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: true, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [
            .init(pattern: #"/(?:\\.|[^/\n])+/[gimsuy]*"#, kind: .string, options: [])
        ],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: #"[+\-*/%=<>!&|^~?:]+"#,
        punctuationPattern: #"[{}\[\]();,.]"#
    )

    static let typescript: LanguageDefinition = {
        var def = javascript
        def.keywords = def.keywords.union([
            "type", "interface", "implements", "enum", "namespace", "module", "declare",
            "abstract", "readonly", "keyof", "infer", "is", "asserts", "satisfies",
            "public", "private", "protected", "override", "as"
        ])
        def.types = def.types.union([
            "string", "number", "boolean", "any", "unknown", "never", "void", "object",
            "Record", "Partial", "Required", "Readonly", "Pick", "Omit", "Array", "Promise"
        ])
        return def
    }()

    static let swift = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func",
            "import", "init", "inout", "internal", "let", "open", "operator", "private",
            "protocol", "public", "rethrows", "static", "struct", "subscript", "typealias",
            "var", "break", "case", "continue", "default", "defer", "do", "else", "fallthrough",
            "for", "guard", "if", "in", "repeat", "return", "switch", "where", "while",
            "as", "Any", "catch", "false", "is", "nil", "super", "self", "Self", "throw",
            "throws", "true", "try", "async", "await", "actor", "some", "opaque", "package",
            "consuming", "borrowing", "nonisolated", "isolated", "macro"
        ],
        types: [
            "Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt8", "UInt16", "UInt32",
            "UInt64", "Float", "Double", "Bool", "String", "Character", "Array", "Dictionary",
            "Set", "Optional", "Result", "Error", "Data", "URL", "UUID", "Date", "CGFloat",
            "NSObject", "NSString", "NSArray", "NSDictionary", "NSNumber", "NSRange",
            "NSAttributedString", "NSColor", "NSFont", "NSTextStorage"
        ],
        booleans: ["true", "false", "nil"],
        lineComment: "//",
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "\"\"\"", close: "\"\"\"", escape: true, multiline: true),
            .init(open: "\"", close: "\"", escape: true, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: #"@[\w]+"#,
        operatorPattern: #"[+\-*/%=<>!&|^~?.]+"#,
        punctuationPattern: #"[{}\[\]();,:]"#
    )

    static let python = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "False", "None", "True", "and", "as", "assert", "async", "await", "break",
            "class", "continue", "def", "del", "elif", "else", "except", "finally", "for",
            "from", "global", "if", "import", "in", "is", "lambda", "nonlocal", "not", "or",
            "pass", "raise", "return", "try", "while", "with", "yield", "match", "case"
        ],
        types: [
            "int", "float", "complex", "str", "bytes", "bool", "list", "dict", "set", "tuple",
            "object", "type", "Exception", "BaseException", "print", "len", "range", "open",
            "enumerate", "zip", "map", "filter", "sorted", "sum", "min", "max", "isinstance",
            "super", "property", "staticmethod", "classmethod", "self", "cls"
        ],
        booleans: ["True", "False", "None"],
        lineComment: "#",
        blockComment: nil,
        stringRules: [
            .init(open: "\"\"\"", close: "\"\"\"", escape: true, multiline: true),
            .init(open: "'''", close: "'''", escape: true, multiline: true),
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: true, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: #"@[\w]+"#,
        operatorPattern: #"[+\-*/%=<>!&|^~]+"#,
        punctuationPattern: #"[{}\[\]();:,.]"#
    )

    static let shell = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "if", "then", "else", "elif", "fi", "for", "while", "until", "do", "done",
            "case", "esac", "function", "select", "time", "coproc", "in", "return",
            "break", "continue", "exit", "export", "local", "readonly", "declare", "typeset",
            "unset", "shift", "source", "eval", "exec", "trap", "wait", "set", "unset"
        ],
        types: [
            "echo", "printf", "read", "cd", "pwd", "ls", "cp", "mv", "rm", "mkdir", "cat",
            "grep", "sed", "awk", "find", "xargs", "chmod", "chown", "curl", "wget", "git",
            "docker", "kubectl", "npm", "yarn", "pnpm", "pip", "python", "python3", "node",
            "bash", "zsh", "sh", "true", "false", "test"
        ],
        booleans: ["true", "false"],
        lineComment: "#",
        blockComment: nil,
        stringRules: [
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: false, multiline: false),
            .init(open: "`", close: "`", escape: true, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [
            .init(pattern: #"-[A-Za-z][\w-]*|--[\w-]+"#, kind: .property, options: [])
        ],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: #"\$\{?[A-Za-z_][\w]*\}?|\$\d+|\$[@*#?$!-]"#,
        operatorPattern: #"[|><&;]+|&&|\|\|"#,
        punctuationPattern: #"[(){}\[\]]"#
    )

    static let sql = LanguageDefinition(
        caseInsensitive: true,
        keywords: [
            "SELECT", "FROM", "WHERE", "AND", "OR", "NOT", "INSERT", "INTO", "VALUES",
            "UPDATE", "SET", "DELETE", "CREATE", "TABLE", "ALTER", "DROP", "JOIN", "LEFT",
            "RIGHT", "INNER", "OUTER", "FULL", "CROSS", "ON", "GROUP", "BY", "ORDER",
            "LIMIT", "OFFSET", "AS", "WITH", "DISTINCT", "HAVING", "UNION", "ALL", "EXISTS",
            "IN", "BETWEEN", "LIKE", "ILIKE", "IS", "NULL", "CASE", "WHEN", "THEN", "ELSE",
            "END", "PRIMARY", "KEY", "FOREIGN", "REFERENCES", "CONSTRAINT", "INDEX", "VIEW",
            "REPLACE", "TRUNCATE", "EXPLAIN", "ANALYZE", "RETURNING", "ASC", "DESC"
        ],
        types: [
            "INT", "INTEGER", "BIGINT", "SMALLINT", "TINYINT", "DECIMAL", "NUMERIC", "FLOAT",
            "REAL", "DOUBLE", "BOOLEAN", "BOOL", "CHAR", "VARCHAR", "TEXT", "DATE", "TIME",
            "TIMESTAMP", "TIMESTAMPTZ", "JSON", "JSONB", "UUID", "BLOB", "BYTEA", "SERIAL",
            "COUNT", "SUM", "AVG", "MIN", "MAX", "COALESCE", "NULLIF", "CAST"
        ],
        booleans: ["TRUE", "FALSE", "NULL"],
        lineComment: "--",
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "'", close: "'", escape: false, multiline: false),
            .init(open: "\"", close: "\"", escape: false, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: #"[=<>!]+|\*|\+|\-|/"#,
        punctuationPattern: #"[(),;.]"#
    )

    static let go = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "break", "case", "chan", "const", "continue", "default", "defer", "else",
            "fallthrough", "for", "func", "go", "goto", "if", "import", "interface", "map",
            "package", "range", "return", "select", "struct", "switch", "type", "var"
        ],
        types: [
            "bool", "byte", "complex64", "complex128", "error", "float32", "float64",
            "int", "int8", "int16", "int32", "int64", "rune", "string", "uint", "uint8",
            "uint16", "uint32", "uint64", "uintptr", "any", "comparable"
        ],
        booleans: ["true", "false", "nil", "iota"],
        lineComment: "//",
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "`", close: "`", escape: false, multiline: true),
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: true, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: #"[+\-*/%=<>!&|^~]+|:=|\.\.\."#,
        punctuationPattern: #"[{}\[\]();,.]"#
    )

    static let rust = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "as", "async", "await", "break", "const", "continue", "crate", "dyn", "else",
            "enum", "extern", "false", "fn", "for", "if", "impl", "in", "let", "loop",
            "match", "mod", "move", "mut", "pub", "ref", "return", "self", "Self", "static",
            "struct", "super", "trait", "true", "type", "unsafe", "use", "where", "while",
            "abstract", "become", "box", "do", "final", "macro", "override", "priv",
            "typeof", "unsized", "virtual", "yield", "try"
        ],
        types: [
            "i8", "i16", "i32", "i64", "i128", "isize", "u8", "u16", "u32", "u64", "u128",
            "usize", "f32", "f64", "bool", "char", "str", "String", "Vec", "Option", "Result",
            "Box", "Rc", "Arc", "Cell", "RefCell", "HashMap", "HashSet", "BTreeMap"
        ],
        booleans: ["true", "false"],
        lineComment: "//",
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "r#\"", close: "\"#", escape: false, multiline: true),
            .init(open: "r\"", close: "\"", escape: false, multiline: true)
            // Note: skip `'` string/char rules so lifetimes like `'a` are not swallowed.
        ],
        numberPattern: commonNumber,
        extraPatterns: [
            .init(pattern: #"\b[\w]+!"#, kind: .variable, options: []),
            .init(pattern: #"'[A-Za-z_][\w]*\b"#, kind: .variable, options: []),
            .init(pattern: #"'.'"#, kind: .string, options: []) // char literals
        ],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: #"[+\-*/%=<>!&|^~?]+|=>|->|::"#,
        punctuationPattern: #"[{}\[\]();,.]"#
    )

    static let cFamily = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "auto", "break", "case", "char", "const", "continue", "default", "do", "double",
            "else", "enum", "extern", "float", "for", "goto", "if", "inline", "int", "long",
            "register", "restrict", "return", "short", "signed", "sizeof", "static", "struct",
            "switch", "typedef", "union", "unsigned", "void", "volatile", "while", "_Bool",
            "_Complex", "_Imaginary", "class", "namespace", "template", "typename", "using",
            "public", "private", "protected", "virtual", "friend", "operator", "new", "delete",
            "try", "catch", "throw", "this", "nullptr", "true", "false", "bool", "wchar_t",
            "constexpr", "noexcept", "override", "final", "mutable", "explicit", "export",
            "concept", "requires", "co_await", "co_return", "co_yield", "alignof", "alignas",
            "nonatomic", "atomic", "retain", "strong", "weak", "assign", "copy", "readonly",
            "readwrite", "getter", "setter", "IBOutlet", "IBAction", "YES", "NO", "nil", "Nil",
            "SEL", "id", "instancetype", "typeof", "__block", "__weak", "__strong"
        ],
        types: [
            "int8_t", "int16_t", "int32_t", "int64_t", "uint8_t", "uint16_t", "uint32_t",
            "uint64_t", "size_t", "ssize_t", "ptrdiff_t", "intptr_t", "uintptr_t", "FILE",
            "NSString", "NSArray", "NSDictionary", "NSObject", "NSInteger", "NSUInteger",
            "CGFloat", "CGRect", "CGPoint", "CGSize", "BOOL"
        ],
        booleans: ["true", "false", "YES", "NO", "nullptr", "NULL", "nil"],
        lineComment: "//",
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "@\"", close: "\"", escape: true, multiline: false),
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: true, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [
            .init(pattern: #"^\s*#\s*\w+.*$"#, kind: .variable, options: [.anchorsMatchLines])
        ],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: #"[+\-*/%=<>!&|^~?:]+|->|\.\.\."#,
        punctuationPattern: #"[{}\[\]();,.]"#
    )

    static let css = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "important", "from", "to", "and", "or", "not", "only"
        ],
        types: [],
        booleans: [],
        lineComment: nil,
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: true, multiline: false)
        ],
        numberPattern: #"\b\d+(?:\.\d+)?(?:px|em|rem|%|vh|vw|deg|s|ms|fr)?\b"#,
        extraPatterns: [
            .init(pattern: #"@[A-Za-z-]+"#, kind: .keyword, options: []),
            .init(pattern: #"#[0-9A-Fa-f]{3,8}\b"#, kind: .number, options: [])
        ],
        propertyPattern: #"(?<=[\{\s;])[A-Za-z-]+(?=\s*:)"#,
        tagPattern: #"^[.#]?[\w-]+(?=\s*[,{])|(?<=,\s*)[.#]?[\w-]+"#,
        variablePattern: #"--[\w-]+|\$[\w-]+"#,
        operatorPattern: nil,
        punctuationPattern: #"[{}:;,()]|#(?![0-9A-Fa-f])"#
    )

    static let hcl = LanguageDefinition(
        caseInsensitive: false,
        keywords: [
            "resource", "provider", "variable", "output", "module", "data", "locals",
            "terraform", "backend", "required_providers", "required_version", "for", "in",
            "if", "else", "endif", "true", "false", "null"
        ],
        types: ["string", "number", "bool", "list", "map", "object", "any", "set", "tuple"],
        booleans: ["true", "false", "null"],
        lineComment: "#",
        blockComment: ("/*", "*/"),
        stringRules: [
            .init(open: "<<EOF", close: "EOF", escape: false, multiline: true),
            .init(open: "\"", close: "\"", escape: true, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [
            .init(pattern: #"//.*$"#, kind: .comment, options: [.anchorsMatchLines])
        ],
        propertyPattern: #"^\s*[\w-]+\s*(?==)"#,
        tagPattern: nil,
        variablePattern: #"\$\{[^}]+\}"#,
        operatorPattern: #"[=<>!]+"#,
        punctuationPattern: #"[{}\[\](),.]"#
    )

    static let dockerfile = LanguageDefinition(
        caseInsensitive: true,
        keywords: [
            "FROM", "RUN", "CMD", "LABEL", "MAINTAINER", "EXPOSE", "ENV", "ADD", "COPY",
            "ENTRYPOINT", "VOLUME", "USER", "WORKDIR", "ARG", "ONBUILD", "STOPSIGNAL",
            "HEALTHCHECK", "SHELL", "AS"
        ],
        types: [],
        booleans: [],
        lineComment: "#",
        blockComment: nil,
        stringRules: [
            .init(open: "\"", close: "\"", escape: true, multiline: false),
            .init(open: "'", close: "'", escape: false, multiline: false)
        ],
        numberPattern: commonNumber,
        extraPatterns: [],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: #"\$\{?[A-Za-z_][\w]*\}?"#,
        operatorPattern: #"\\"#,
        punctuationPattern: #"[\[\],=]"#
    )

    static let markdown = LanguageDefinition(
        caseInsensitive: false,
        keywords: [],
        types: [],
        booleans: [],
        lineComment: nil,
        blockComment: nil,
        stringRules: [],
        numberPattern: "",
        extraPatterns: [
            .init(pattern: #"^#{1,6}\s+.+$"#, kind: .tag, options: [.anchorsMatchLines]),
            .init(pattern: #"```[\s\S]*?```"#, kind: .string, options: []),
            .init(pattern: #"`[^`\n]+`"#, kind: .string, options: []),
            .init(pattern: #"\*\*[^*\n]+\*\*|__[^_\n]+__"#, kind: .keyword, options: []),
            .init(pattern: #"\*[^*\n]+\*|_[^_\n]+_"#, kind: .variable, options: []),
            .init(pattern: #"\[([^\]]+)\]\([^)]+\)"#, kind: .property, options: []),
            .init(pattern: #"^>\s?.+$"#, kind: .comment, options: [.anchorsMatchLines]),
            .init(pattern: #"^\s*[-*+]\s+"#, kind: .punctuation, options: [.anchorsMatchLines])
        ],
        propertyPattern: nil,
        tagPattern: nil,
        variablePattern: nil,
        operatorPattern: nil,
        punctuationPattern: nil
    )
}
