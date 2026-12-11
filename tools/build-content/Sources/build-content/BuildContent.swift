import ArgumentParser
import ContentCatalog
import Foundation

@main
struct BuildContent: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "build-content",
        abstract: "Builds the app's offline content from Swift Algorithm Club plus our catalogue (docs/SPEC.md §6).",
        subcommands: [OutlineCommand.self],
        defaultSubcommand: OutlineCommand.self
    )
}

struct OutlineCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "outline",
        abstract: "Parse the SAC README outline, merge catalog.yml, and fail on any upstream topic that's in neither."
    )

    @Option(help: "The SAC checkout.")
    var upstream = "content/upstream"

    @Option(help: "The catalogue to merge.")
    var catalog = "content/catalog.yml"

    @Option(help: "Write the merged outline as JSON here.")
    var output: String?

    @Flag(help: "Also print notes (placeholders, skipped links).")
    var verbose = false

    func run() throws {
        let upstreamURL = URL(filePath: upstream, directoryHint: .isDirectory)
        let readme = try String(contentsOf: upstreamURL.appending(path: "README.markdown"), encoding: .utf8)
        let catalogURL = URL(filePath: catalog)
        let catalogValue = FileManager.default.fileExists(atPath: catalog)
            ? try Catalog.decode(yaml: String(contentsOf: catalogURL, encoding: .utf8))
            : Catalog()

        let (outline, diagnostics) = OutlineBuilder.build(readme: readme, catalog: catalogValue, upstream: try UpstreamTree(root: upstreamURL))

        for diagnostic in diagnostics where verbose || diagnostic.severity != .note {
            FileHandle.standardError.write(Data("\(diagnostic)\n".utf8))
        }

        let topics = outline.allTopics
        let categories = outline.groups.reduce(0) { $0 + $1.categories.count }
        print("Outline: \(outline.introduction.count) intro, \(outline.gettingStarted.count) getting started, \(categories) categories in \(outline.groups.count) groups, \(Set(topics.map(\.path)).count) unique topics")

        if let output {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(outline).write(to: URL(filePath: output))
        }

        if diagnostics.hasErrors {
            let count = diagnostics.filter { $0.severity == .error }.count
            FileHandle.standardError.write(Data("\(count) error(s)\n".utf8))
            throw ExitCode.failure
        }
    }
}
