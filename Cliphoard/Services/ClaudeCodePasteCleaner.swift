import Foundation

enum ClaudeCodePasteCleaner {
    private static let markers: Set<Character> = ["⏺", "●", "❯", "⎿", "✻"]
    private static let sentenceTerminators: Set<Character> = [".", "!", "?", ":"]
    private static let terminalApps: Set<String> = [
        "Terminal", "iTerm2", "iTerm", "Ghostty", "Warp", "kitty",
        "Alacritty", "WezTerm", "Hyper", "Tabby"
    ]

    static func cleanIfNeeded(_ text: String, sourceApp: String? = nil) -> String {
        guard shouldClean(text, sourceApp: sourceApp) else { return text }
        return clean(text)
    }

    private static func shouldClean(_ text: String, sourceApp: String?) -> Bool {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)

        for line in lines {
            let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
            guard let first = trimmed.first, markers.contains(first) else { continue }
            let rest = trimmed.dropFirst()
            if rest.isEmpty || rest.first == " " || rest.first == "\t" {
                return true
            }
        }

        if let sourceApp, terminalApps.contains(sourceApp), lines.count >= 2 {
            for i in 1..<lines.count {
                if isWrapPair(prev: String(lines[i - 1]), curr: String(lines[i])) {
                    return true
                }
            }
        }

        return false
    }

    private static func isWrapPair(prev: String, curr: String) -> Bool {
        let prevTrimmed = prev.trimmingCharacters(in: .whitespaces)
        guard prevTrimmed.count >= 40 else { return false }
        guard let lastChar = prevTrimmed.last(where: { $0 != " " && $0 != "\t" }) else { return false }
        guard !sentenceTerminators.contains(lastChar) else { return false }
        let currTrimmed = curr.drop(while: { $0 == " " || $0 == "\t" })
        guard let firstNonSpace = currTrimmed.first, firstNonSpace.isLowercase else { return false }
        return true
    }

    private static func clean(_ text: String) -> String {
        let stripped = text
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { stripMarker(String($0)) }

        var output: [String] = []
        for line in stripped {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if !output.isEmpty, output.last != "" {
                    output.append("")
                }
                continue
            }
            if let last = output.last, !last.isEmpty, isWrapPair(prev: last, curr: trimmed) {
                output[output.count - 1] = collapseWhitespace(last + " " + trimmed)
            } else {
                output.append(trimmed)
            }
        }

        while output.last == "" { output.removeLast() }
        return output.joined(separator: "\n")
    }

    private static func stripMarker(_ line: String) -> String {
        var s = Substring(line)
        while let f = s.first, f == " " || f == "\t" { s = s.dropFirst() }
        guard let first = s.first, markers.contains(first) else { return line }
        s = s.dropFirst()
        while let f = s.first, f == " " || f == "\t" { s = s.dropFirst() }
        return String(s)
    }

    private static func collapseWhitespace(_ s: String) -> String {
        var result = ""
        result.reserveCapacity(s.count)
        var lastWasSpace = false
        for ch in s {
            if ch == " " || ch == "\t" {
                if !lastWasSpace {
                    result.append(" ")
                    lastWasSpace = true
                }
            } else {
                result.append(ch)
                lastWasSpace = false
            }
        }
        return result
    }
}
