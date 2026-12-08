import Foundation
import GRDB

enum ClipboardType: String, Codable, DatabaseValueConvertible {
    case text
    case image
    case file
    case rtf
}

struct ClipboardItem: Identifiable, Codable, Equatable {
    var id: UUID
    var type: ClipboardType
    var textContent: String?
    var filePath: String?
    var originalFileName: String?
    var fileSize: Int64
    var imageWidth: Int?
    var imageHeight: Int?
    var createdAt: Date
    var sourceApp: String?
    var contentHash: String?
    var wasCleaned: Bool

    init(
        id: UUID = UUID(),
        type: ClipboardType,
        textContent: String? = nil,
        filePath: String? = nil,
        originalFileName: String? = nil,
        fileSize: Int64 = 0,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        createdAt: Date = Date(),
        sourceApp: String? = nil,
        contentHash: String? = nil,
        wasCleaned: Bool = false
    ) {
        self.id = id
        self.type = type
        self.textContent = textContent
        self.filePath = filePath
        self.originalFileName = originalFileName
        self.fileSize = fileSize
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.createdAt = createdAt
        self.sourceApp = sourceApp
        self.contentHash = contentHash
        self.wasCleaned = wasCleaned
    }

    var displayTitle: String {
        switch type {
        case .text, .rtf:
            let text = textContent ?? ""
            let firstLine = text.components(separatedBy: .newlines).first ?? text
            let trimmed = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.count > 50 {
                return String(trimmed.prefix(50)) + "..."
            }
            return trimmed.isEmpty ? "(empty)" : trimmed
        case .image:
            if let width = imageWidth, let height = imageHeight {
                return "Image \(width)×\(height)"
            }
            return "Image"
        case .file:
            return originalFileName ?? "File"
        }
    }

    var formattedDate: String {
        let formatter = DateFormatter()
        let calendar = Calendar.current

        if calendar.isDateInToday(createdAt) {
            formatter.dateFormat = "'Today' h:mm a"
        } else if calendar.isDateInYesterday(createdAt) {
            formatter.dateFormat = "'Yesterday' h:mm a"
        } else {
            formatter.dateFormat = "MMM d, h:mm a"
        }

        return formatter.string(from: createdAt)
    }

    var icon: String {
        switch type {
        case .text: return "text.alignleft"
        case .image: return "photo"
        case .file: return "doc"
        case .rtf: return "text.alignleft"
        }
    }
}

extension ClipboardItem: FetchableRecord, PersistableRecord {
    static let databaseTableName = "clipboard_items"

    enum Columns: String, ColumnExpression {
        case id, type, textContent, filePath, originalFileName
        case fileSize, imageWidth, imageHeight, createdAt, sourceApp, contentHash
        case wasCleaned
    }
}
