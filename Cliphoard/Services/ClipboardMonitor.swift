import Foundation
import AppKit
import CryptoKit

class ClipboardMonitor {
    private let store: ClipboardStore
    private var timer: Timer?
    private var lastChangeCount: Int = 0

    private var maxFileSizeBytes: Int64 {
        let mb = UserDefaults.standard.integer(forKey: "maxFileSize")
        let size = mb > 0 ? mb : 100
        return Int64(size) * 1024 * 1024
    }

    private var contentStorage: ContentStorage {
        store.contentStorage
    }

    init(store: ClipboardStore) {
        self.store = store
        self.lastChangeCount = NSPasteboard.general.changeCount
    }

    func startMonitoring() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }

    private func checkPasteboard() {
        let pasteboard = NSPasteboard.general
        let currentChangeCount = pasteboard.changeCount

        guard currentChangeCount != lastChangeCount else { return }
        lastChangeCount = currentChangeCount

        processClipboardContent(pasteboard)
    }

    private func processClipboardContent(_ pasteboard: NSPasteboard) {
        let sourceApp = NSWorkspace.shared.frontmostApplication?.localizedName

        if let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !fileURLs.isEmpty {
            for url in fileURLs {
                processFileURL(url, sourceApp: sourceApp)
            }
            return
        }

        if let image = NSImage(pasteboard: pasteboard) {
            processImage(image, sourceApp: sourceApp)
            return
        }

        if let rtfData = pasteboard.data(forType: .rtf),
           let rtfString = NSAttributedString(rtf: rtfData, documentAttributes: nil)?.string {
            processRTF(rtfData: rtfData, textContent: rtfString, sourceApp: sourceApp)
            return
        }

        if let string = pasteboard.string(forType: .string) {
            processText(string, sourceApp: sourceApp)
            return
        }
    }

    private func processText(_ text: String, sourceApp: String?) {
        let cleaned = ClaudeCodePasteCleaner.cleanIfNeeded(text, sourceApp: sourceApp)
        let wasCleaned = cleaned != text
        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let hash = sha256(cleaned)

        do {
            if let existing = try store.findItem(withHash: hash) {
                try store.moveToTop(existing)
                return
            }

            let item = ClipboardItem(
                type: .text,
                textContent: cleaned,
                fileSize: Int64(cleaned.utf8.count),
                sourceApp: sourceApp,
                contentHash: hash,
                wasCleaned: wasCleaned
            )

            try store.insert(item)
        } catch {
            print("Failed to save text item: \(error)")
        }
    }

    private func processRTF(rtfData: Data, textContent: String, sourceApp: String?) {
        let hash = sha256(rtfData)

        do {
            if let existing = try store.findItem(withHash: hash) {
                try store.moveToTop(existing)
                return
            }

            let item = ClipboardItem(
                type: .text,
                textContent: textContent,
                fileSize: Int64(rtfData.count),
                sourceApp: sourceApp,
                contentHash: hash
            )

            try store.insert(item)
        } catch {
            print("Failed to save RTF item: \(error)")
        }
    }

    private func processImage(_ image: NSImage, sourceApp: String?) {
        guard let tiffData = image.tiffRepresentation else { return }

        let hash = sha256(tiffData)

        do {
            if let existing = try store.findItem(withHash: hash) {
                try store.moveToTop(existing)
                return
            }

            let id = UUID()
            guard let filePath = contentStorage.saveImage(image, id: id) else {
                print("Failed to save image to disk")
                return
            }

            let size = image.size
            let item = ClipboardItem(
                id: id,
                type: .image,
                filePath: filePath,
                fileSize: Int64(tiffData.count),
                imageWidth: Int(size.width),
                imageHeight: Int(size.height),
                sourceApp: sourceApp,
                contentHash: hash
            )

            try store.insert(item)
        } catch {
            print("Failed to save image item: \(error)")
        }
    }

    private func processFileURL(_ url: URL, sourceApp: String?) {
        guard url.isFileURL else { return }

        let fileSize = contentStorage.fileSizeBytes(at: url.path)
        guard fileSize <= maxFileSizeBytes else {
            print("File too large: \(fileSize) bytes")
            return
        }

        guard let hash = sha256(fileAt: url) else { return }

        do {
            if let existing = try store.findItem(withHash: hash) {
                try store.moveToTop(existing)
                return
            }

            guard let data = try? Data(contentsOf: url) else { return }

            let id = UUID()
            guard let filePath = contentStorage.saveFile(data, id: id, originalName: url.lastPathComponent) else {
                print("Failed to save file to disk")
                return
            }

            let item = ClipboardItem(
                id: id,
                type: .file,
                textContent: url.lastPathComponent,
                filePath: filePath,
                originalFileName: url.lastPathComponent,
                fileSize: fileSize,
                sourceApp: sourceApp,
                contentHash: hash
            )

            try store.insert(item)
        } catch {
            print("Failed to save file item: \(error)")
        }
    }

    private func sha256(_ string: String) -> String {
        sha256(Data(string.utf8))
    }

    private func sha256(_ data: Data) -> String {
        let hash = SHA256.hash(data: data)
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }

    private func sha256(fileAt url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }

        var hasher = SHA256()
        let chunkSize = 64 * 1024

        while autoreleasepool(invoking: {
            let chunk = handle.readData(ofLength: chunkSize)
            guard !chunk.isEmpty else { return false }
            hasher.update(data: chunk)
            return true
        }) {}

        let hash = hasher.finalize()
        return hash.compactMap { String(format: "%02x", $0) }.joined()
    }
}
