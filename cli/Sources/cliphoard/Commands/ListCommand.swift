import ArgumentParser
import Foundation

struct ListCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "list",
        abstract: "List recent clipboard items (newest first)."
    )

    @Option(name: .shortAndLong, help: "Maximum number of items to print.")
    var limit: Int = 50

    @Flag(name: .long, help: "Tab-separated output: id, type, source, createdAt, preview.")
    var tsv: Bool = false

    func run() throws {
        let store = try openStore()
        let items = try store.fetchAll(limit: limit)
        printItems(items, tsv: tsv)
    }
}

func printItems(_ items: [ClipboardItem], tsv: Bool) {
    if tsv {
        for item in items {
            let row: [String] = [
                item.id.uuidString,
                item.type.rawValue,
                item.sourceApp ?? "",
                item.createdAt.iso8601,
                onelinePreview(item),
            ]
            print(row.joined(separator: "\t"))
        }
    } else {
        for (i, item) in items.enumerated() {
            let preview = onelinePreview(item, maxLen: 60)
            let source = item.sourceApp.map { " [\($0)]" } ?? ""
            let idx = String(i).padding(toLength: 3, withPad: " ", startingAt: 0)
            let type = item.type.rawValue.padding(toLength: 5, withPad: " ", startingAt: 0)
            print("\(idx)  \(type)  \(preview)\(source)")
        }
    }
}
