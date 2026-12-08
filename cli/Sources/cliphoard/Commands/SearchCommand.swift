import ArgumentParser
import Foundation

struct SearchCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "search",
        abstract: "Search clipboard items via FTS5."
    )

    @Argument(help: "Query string.")
    var query: String

    @Option(name: .shortAndLong, help: "Maximum number of items to print.")
    var limit: Int = 50

    @Flag(name: .long, help: "Tab-separated output.")
    var tsv: Bool = false

    func run() throws {
        let store = try openStore()
        let items = try store.search(query: query, limit: limit)
        printItems(items, tsv: tsv)
    }
}
