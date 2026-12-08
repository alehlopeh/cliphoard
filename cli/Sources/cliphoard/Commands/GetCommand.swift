import ArgumentParser
import Foundation

struct GetCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "get",
        abstract: "Print the content (or path) of a single item to stdout."
    )

    @Argument(help: "Item index (0 = newest), full UUID, or UUID prefix.")
    var ref: String

    @Flag(name: .long, help: "For file/image items, print the on-disk path. (Default for these types.)")
    var path: Bool = false

    @Option(name: .shortAndLong, help: "How many recent items to consider when resolving an index.")
    var window: Int = 1000

    func run() throws {
        let store = try openStore()
        let items = try store.fetchAll(limit: window)
        let item = try resolveItem(ref, in: items)

        switch item.type {
        case .text, .rtf:
            if path, let p = item.filePath {
                print(p)
            } else {
                FileHandle.standardOutput.write(Data((item.textContent ?? "").utf8))
            }
        case .image, .file:
            guard let p = item.filePath else {
                throw CliphoardError.notFound("\(item.id) has no on-disk file")
            }
            print(p)
        }
    }
}
