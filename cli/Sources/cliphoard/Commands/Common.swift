import Foundation

enum CliphoardError: Error, CustomStringConvertible {
    case notFound(String)
    case invalidIndex(Int)

    var description: String {
        switch self {
        case .notFound(let s): return "not found: \(s)"
        case .invalidIndex(let i): return "index out of range: \(i)"
        }
    }
}

func openStore() throws -> ClipboardStore {
    return try ClipboardStore()
}

func resolveItem(_ ref: String, in items: [ClipboardItem]) throws -> ClipboardItem {
    if let n = Int(ref) {
        guard n >= 0 && n < items.count else { throw CliphoardError.invalidIndex(n) }
        return items[n]
    }
    if let uuid = UUID(uuidString: ref), let match = items.first(where: { $0.id == uuid }) {
        return match
    }
    if let match = items.first(where: { $0.id.uuidString.lowercased().hasPrefix(ref.lowercased()) }) {
        return match
    }
    throw CliphoardError.notFound(ref)
}

func onelinePreview(_ item: ClipboardItem, maxLen: Int = 80) -> String {
    let raw: String
    switch item.type {
    case .text, .rtf:
        raw = item.textContent ?? ""
    case .image:
        if let w = item.imageWidth, let h = item.imageHeight {
            return "[image \(w)x\(h)]"
        }
        return "[image]"
    case .file:
        return "[file: \(item.originalFileName ?? "unknown")]"
    }

    let collapsed = raw
        .replacingOccurrences(of: "\n", with: " ")
        .replacingOccurrences(of: "\t", with: " ")
        .trimmingCharacters(in: .whitespaces)
    if collapsed.count > maxLen {
        return String(collapsed.prefix(maxLen)) + "…"
    }
    return collapsed
}

extension Date {
    var iso8601: String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: self)
    }
}
