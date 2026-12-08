import AppKit

struct CodeHighlighter {

    struct Theme {
        let keyword: NSColor
        let string: NSColor
        let comment: NSColor
        let number: NSColor
        let type: NSColor
        let preprocessor: NSColor
        let plain: NSColor
        let background: NSColor

        static var dark: Theme {
            Theme(
                keyword: NSColor(red: 0.78, green: 0.46, blue: 0.83, alpha: 1),     // purple
                string: NSColor(red: 0.87, green: 0.45, blue: 0.40, alpha: 1),      // red
                comment: NSColor(red: 0.45, green: 0.50, blue: 0.55, alpha: 1),     // gray
                number: NSColor(red: 0.82, green: 0.75, blue: 0.50, alpha: 1),      // yellow
                type: NSColor(red: 0.40, green: 0.75, blue: 0.82, alpha: 1),        // teal
                preprocessor: NSColor(red: 0.87, green: 0.55, blue: 0.35, alpha: 1),// orange
                plain: NSColor(red: 0.85, green: 0.85, blue: 0.85, alpha: 1),
                background: NSColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 1)
            )
        }

        static var light: Theme {
            Theme(
                keyword: NSColor(red: 0.60, green: 0.25, blue: 0.65, alpha: 1),
                string: NSColor(red: 0.75, green: 0.22, blue: 0.17, alpha: 1),
                comment: NSColor(red: 0.40, green: 0.45, blue: 0.50, alpha: 1),
                number: NSColor(red: 0.11, green: 0.43, blue: 0.69, alpha: 1),
                type: NSColor(red: 0.11, green: 0.50, blue: 0.52, alpha: 1),
                preprocessor: NSColor(red: 0.72, green: 0.40, blue: 0.15, alpha: 1),
                plain: NSColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1),
                background: NSColor(red: 0.97, green: 0.97, blue: 0.97, alpha: 1)
            )
        }

        static var current: Theme {
            NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .dark : .light
        }
    }

    private static let keywords: Set<String> = [
        // Swift / C / C++ / ObjC / Java / Kotlin
        "func", "var", "let", "class", "struct", "enum", "protocol", "extension",
        "import", "return", "if", "else", "guard", "switch", "case", "default",
        "for", "while", "repeat", "break", "continue", "in", "where", "do",
        "try", "catch", "throw", "throws", "async", "await", "self", "super",
        "init", "deinit", "nil", "true", "false", "static", "private", "public",
        "internal", "fileprivate", "open", "override", "final", "lazy", "weak",
        "unowned", "mutating", "nonmutating", "typealias", "associatedtype",
        "some", "any", "is", "as", "new", "delete", "void", "int", "float",
        "double", "char", "bool", "string", "const", "volatile", "extern",
        "typedef", "sizeof", "namespace", "using", "template", "typename",
        "virtual", "abstract", "interface", "implements", "extends", "package",
        "this", "null", "boolean", "instanceof", "synchronized", "native",
        "final", "volatile", "transient", "val", "fun", "object", "companion",
        "when", "sealed", "data", "inline", "suspend",
        // Python
        "def", "lambda", "yield", "from", "with", "as", "pass", "raise",
        "except", "finally", "global", "nonlocal", "assert", "del", "and",
        "or", "not", "None", "True", "False", "print", "range", "len",
        // JavaScript / TypeScript
        "function", "const", "undefined", "typeof", "export",
        "require", "module", "async", "await", "of", "type", "declare",
        "readonly", "keyof", "infer", "never", "unknown",
        // Rust
        "fn", "mod", "use", "crate", "pub", "impl", "trait", "move",
        "ref", "match", "loop", "unsafe", "extern", "dyn",
        // Go
        "go", "chan", "select", "defer", "goroutine", "map", "make",
        "append", "copy", "panic", "recover",
        // Ruby
        "begin", "rescue", "ensure", "end", "module", "attr_reader",
        "attr_writer", "attr_accessor", "puts", "require_relative",
        // SQL
        "SELECT", "FROM", "WHERE", "INSERT", "UPDATE", "DELETE", "CREATE",
        "DROP", "ALTER", "TABLE", "INDEX", "JOIN", "LEFT", "RIGHT", "INNER",
        "OUTER", "ON", "GROUP", "BY", "ORDER", "HAVING", "LIMIT", "OFFSET",
        "AND", "OR", "NOT", "NULL", "INTO", "VALUES", "SET", "AS",
        // Shell
        "echo", "exit", "fi", "then", "elif", "esac", "done",
    ]

    static func looksLikeCode(_ text: String) -> Bool {
        let lines = text.components(separatedBy: .newlines)
        guard lines.count >= 2 else { return false }

        let sample = String(text.prefix(2000))
        return sample.range(
            of: #"(?m)^\s*(func |function |def |fn |class |import |from |const |let |var |pub |impl )"#,
            options: .regularExpression
        ) != nil
    }

    static func highlight(_ text: String) -> NSAttributedString {
        let theme = Theme.current
        let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)

        let result = NSMutableAttributedString(string: text, attributes: [
            .foregroundColor: theme.plain,
            .font: font
        ])

        let fullRange = NSRange(location: 0, length: result.length)

        // Track ranges that are already highlighted (comments/strings take priority)
        var reserved = [NSRange]()

        // Multi-line comments /* ... */
        applyPattern(#"/\*[\s\S]*?\*/"#, to: result, in: fullRange, color: theme.comment, reserved: &reserved, dotMatchesNewlines: true)

        // Single-line comments // ...
        applyPattern(#"//[^\n]*"#, to: result, in: fullRange, color: theme.comment, reserved: &reserved)

        // Hash comments # ...
        applyPattern(#"(?m)^\s*#[^\n]*"#, to: result, in: fullRange, color: theme.comment, reserved: &reserved)

        // Double-quoted strings (with escape handling)
        applyPattern(#""(?:[^"\\]|\\.)*""#, to: result, in: fullRange, color: theme.string, reserved: &reserved)

        // Single-quoted strings
        applyPattern(#"'(?:[^'\\]|\\.)*'"#, to: result, in: fullRange, color: theme.string, reserved: &reserved)

        // Backtick strings (JS template literals)
        applyPattern(#"`(?:[^`\\]|\\.)*`"#, to: result, in: fullRange, color: theme.string, reserved: &reserved)

        // Triple-quoted strings (Python/Swift)
        applyPattern(#""{3}[\s\S]*?"{3}"#, to: result, in: fullRange, color: theme.string, reserved: &reserved, dotMatchesNewlines: true)

        // Numbers (int, float, hex)
        applyPattern(#"\b(?:0x[0-9a-fA-F]+|0b[01]+|0o[0-7]+|\d+\.?\d*(?:[eE][+-]?\d+)?)\b"#, to: result, in: fullRange, color: theme.number, reserved: &reserved)

        // Preprocessor directives
        applyPattern(#"(?m)^\s*#\s*(?:include|import|define|ifdef|ifndef|endif|pragma|if|else|elif)\b[^\n]*"#, to: result, in: fullRange, color: theme.preprocessor, reserved: &reserved)

        // Keywords
        applyKeywords(to: result, in: fullRange, color: theme.keyword, reserved: &reserved)

        // Type-like identifiers (PascalCase)
        applyPattern(#"\b[A-Z][a-zA-Z0-9]*(?=[\s<\.\(,:\)])"#, to: result, in: fullRange, color: theme.type, reserved: &reserved)

        return result
    }

    private static func applyPattern(
        _ pattern: String,
        to attrString: NSMutableAttributedString,
        in range: NSRange,
        color: NSColor,
        reserved: inout [NSRange],
        dotMatchesNewlines: Bool = false
    ) {
        var options: NSRegularExpression.Options = []
        if dotMatchesNewlines { options.insert(.dotMatchesLineSeparators) }

        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return }
        let matches = regex.matches(in: attrString.string, range: range)

        for match in matches {
            let matchRange = match.range
            guard !overlaps(matchRange, with: reserved) else { continue }
            attrString.addAttribute(.foregroundColor, value: color, range: matchRange)
            reserved.append(matchRange)
        }
    }

    private static func applyKeywords(
        to attrString: NSMutableAttributedString,
        in range: NSRange,
        color: NSColor,
        reserved: inout [NSRange]
    ) {
        guard let regex = try? NSRegularExpression(pattern: #"\b[a-zA-Z_]\w*\b"#) else { return }
        let matches = regex.matches(in: attrString.string, range: range)
        let str = attrString.string as NSString

        for match in matches {
            let matchRange = match.range
            guard !overlaps(matchRange, with: reserved) else { continue }
            let word = str.substring(with: matchRange)
            if keywords.contains(word) {
                attrString.addAttribute(.foregroundColor, value: color, range: matchRange)
                reserved.append(matchRange)
            }
        }
    }

    private static func overlaps(_ range: NSRange, with ranges: [NSRange]) -> Bool {
        for r in ranges {
            if range.location < r.location + r.length && r.location < range.location + range.length {
                return true
            }
        }
        return false
    }
}
