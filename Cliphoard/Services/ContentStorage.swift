import Foundation
import AppKit

class ContentStorage {
    private let itemsDirectory: URL
    private let imagesDirectory: URL
    private let filesDirectory: URL

    init() {
        itemsDirectory = ClipboardStore.applicationSupportURL.appendingPathComponent("items", isDirectory: true)
        imagesDirectory = itemsDirectory.appendingPathComponent("images", isDirectory: true)
        filesDirectory = itemsDirectory.appendingPathComponent("files", isDirectory: true)

        for dir in [itemsDirectory, imagesDirectory, filesDirectory] {
            if !FileManager.default.fileExists(atPath: dir.path) {
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            }
        }
    }

    func saveImage(_ image: NSImage, id: UUID) -> String? {
        guard let tiffData = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiffData),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            return nil
        }

        let fileName = "\(id.uuidString).png"
        let filePath = imagesDirectory.appendingPathComponent(fileName)

        do {
            try pngData.write(to: filePath)
            return filePath.path
        } catch {
            print("Failed to save image: \(error)")
            return nil
        }
    }

    func saveFile(_ data: Data, id: UUID, originalName: String?) -> String? {
        let ext: String = {
            guard let name = originalName else { return "dat" }
            let pathExt = (name as NSString).pathExtension
            return pathExt.isEmpty ? "dat" : pathExt
        }()
        let fileName = "\(id.uuidString).\(ext)"
        let filePath = filesDirectory.appendingPathComponent(fileName)

        do {
            try data.write(to: filePath)
            return filePath.path
        } catch {
            print("Failed to save file: \(error)")
            return nil
        }
    }

    func loadImage(from path: String) -> NSImage? {
        NSImage(contentsOfFile: path)
    }

    func loadData(from path: String) -> Data? {
        try? Data(contentsOf: URL(fileURLWithPath: path))
    }

    func deleteFile(at path: String) {
        try? FileManager.default.removeItem(atPath: path)
    }

    func fileSizeBytes(at path: String) -> Int64 {
        let attrs = try? FileManager.default.attributesOfItem(atPath: path)
        return attrs?[.size] as? Int64 ?? 0
    }
}
