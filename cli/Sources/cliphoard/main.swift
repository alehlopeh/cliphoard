import ArgumentParser
import Foundation

struct Cliphoard: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "cliphoard",
        abstract: "Query and operate on Cliphoard clipboard history.",
        subcommands: [
            ListCommand.self,
            SearchCommand.self,
            GetCommand.self,
            CopyCommand.self,
        ],
        defaultSubcommand: ListCommand.self
    )
}

Cliphoard.main()
