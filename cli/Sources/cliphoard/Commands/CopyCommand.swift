import ArgumentParser
import AppKit
import Foundation

struct CopyCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "copy",
        abstract: "Push a clipboard item back onto NSPasteboard."
    )

    @Argument(help: "Item index (0 = newest), full UUID, or UUID prefix.")
    var ref: String

    @Option(name: .shortAndLong, help: "How many recent items to consider when resolving an index.")
    var window: Int = 1000

    func run() throws {
        let store = try openStore()
        let items = try store.fetchAll(limit: window)
        let item = try resolveItem(ref, in: items)

        let pb = NSPasteboard.general
        pb.clearContents()

        switch item.type {
        case .text, .rtf:
            pb.setString(item.textContent ?? "", forType: .string)
        case .image:
            guard let p = item.filePath, let img = NSImage(contentsOfFile: p) else {
                throw CliphoardError.notFound("image data missing for \(item.id)")
            }
            pb.writeObjects([img])
        case .file:
            guard let p = item.filePath else {
                throw CliphoardError.notFound("file path missing for \(item.id)")
            }
            let url = URL(fileURLWithPath: p)
            pb.writeObjects([url as NSURL])
        }

        FileHandle.standardError.write(Data("copied: \(item.id)\n".utf8))
    }
}
