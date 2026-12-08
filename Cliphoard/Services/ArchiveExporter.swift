import Foundation

enum ArchiveExporter {
    struct ExportItem {
        let id: UUID
        let type: ClipboardType
        let filePath: String
        let originalFileName: String?
        let createdAt: Date
        let sourceApp: String?
    }

    enum ExportError: Error, LocalizedError {
        case zipFailed(status: Int32, message: String)
        case noFiles

        var errorDescription: String? {
            switch self {
            case .zipFailed(let status, let message):
                return "zip exited with status \(status): \(message)"
            case .noFiles:
                return "no files to export"
            }
        }
    }

    static func export(_ items: [ExportItem], to destination: URL) throws {
        guard !items.isEmpty else { throw ExportError.noFiles }

        let fm = FileManager.default
        let staging = fm.temporaryDirectory.appendingPathComponent("cliphoard-export-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }

        var manifest: [[String: Any]] = []
        var taken: Set<String> = []

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        for item in items {
            let source = URL(fileURLWithPath: item.filePath)
            let base = preferredName(for: item, source: source)
            let unique = uniqueName(base, taken: &taken)
            let dest = staging.appendingPathComponent(unique)
            try fm.copyItem(at: source, to: dest)

            manifest.append([
                "id": item.id.uuidString,
                "fileName": unique,
                "originalFileName": item.originalFileName ?? "",
                "type": item.type.rawValue,
                "createdAt": iso.string(from: item.createdAt),
                "sourceApp": item.sourceApp ?? ""
            ])
        }

        let manifestData = try JSONSerialization.data(
            withJSONObject: manifest,
            options: [.prettyPrinted, .sortedKeys]
        )
        try manifestData.write(to: staging.appendingPathComponent("manifest.json"))

        try? fm.removeItem(at: destination)

        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        task.currentDirectoryURL = staging
        task.arguments = ["-rq", destination.path, "."]

        let errPipe = Pipe()
        task.standardError = errPipe
        try task.run()
        task.waitUntilExit()

        if task.terminationStatus != 0 {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errMsg = String(data: errData, encoding: .utf8) ?? ""
            throw ExportError.zipFailed(status: task.terminationStatus, message: errMsg)
        }
    }

    private static func preferredName(for item: ExportItem, source: URL) -> String {
        if let original = item.originalFileName, !original.isEmpty {
            return original
        }
        let lastComponent = source.lastPathComponent
        if !lastComponent.isEmpty {
            return lastComponent
        }
        return item.id.uuidString
    }

    private static func uniqueName(_ base: String, taken: inout Set<String>) -> String {
        if !taken.contains(base) {
            taken.insert(base)
            return base
        }
        let url = URL(fileURLWithPath: base)
        let stem = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var i = 2
        while true {
            let candidate = ext.isEmpty ? "\(stem) (\(i))" : "\(stem) (\(i)).\(ext)"
            if !taken.contains(candidate) {
                taken.insert(candidate)
                return candidate
            }
            i += 1
        }
    }
}
