import ArgumentParser
import ContentCatalog
import Foundation
#if canImport(AppKit)
import AppKit
#endif

@main
struct BuildContent: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "build-content",
        abstract: "Builds the app's offline content from Swift Algorithm Club plus our catalogue and overlay (docs/SPEC.md §6).",
        subcommands: [BundleCommand.self, OutlineCommand.self],
        defaultSubcommand: BundleCommand.self
    )
}

struct ContentOptions: ParsableArguments {
    @Option(help: "The SAC checkout.")
    var upstream = "content/upstream"

    @Option(help: "Our corrections and new articles, layered over upstream.")
    var overlay = "content/overlay"

    @Option(help: "The catalogue to merge.")
    var catalog = "content/catalog.yml"

    @Flag(help: "Also print notes (placeholders, skipped links).")
    var verbose = false

    var source: ContentSource {
        ContentSource(upstream: URL(filePath: upstream, directoryHint: .isDirectory), overlay: URL(filePath: overlay, directoryHint: .isDirectory))
    }

    func buildOutline() throws -> (Outline, [Diagnostic]) {
        let source = self.source
        let readme = String(decoding: try source.read("README.markdown"), as: UTF8.self)
        let catalogValue = FileManager.default.fileExists(atPath: catalog)
            ? try Catalog.decode(yaml: String(contentsOf: URL(filePath: catalog), encoding: .utf8))
            : Catalog()
        var (outline, diagnostics) = OutlineBuilder.build(readme: readme, catalog: catalogValue, upstream: try UpstreamTree(roots: source.roots))
        diagnostics += Self.checkIcons(in: outline)
        return (outline, diagnostics)
    }

    /// Icons are SF Symbol names. On macOS, check them against the installed symbol set so a typo
    /// fails here rather than showing a blank in the app.
    static func checkIcons(in outline: Outline) -> [Diagnostic] {
        #if canImport(AppKit)
        return OutlineBuilder.icons(in: outline).compactMap { icon, usedBy in
            NSImage(systemSymbolName: icon, accessibilityDescription: nil) == nil
                ? .error("catalog.yml: \(usedBy) has icon \"\(icon)\", which isn't an SF Symbol")
                : nil
        }
        #else
        return [.note("SF Symbol names weren't checked (needs macOS)")]
        #endif
    }

    func report(_ diagnostics: [Diagnostic]) throws {
        for diagnostic in diagnostics where verbose || diagnostic.severity != .note {
            FileHandle.standardError.write(Data("\(diagnostic)\n".utf8))
        }
        let errors = diagnostics.filter { $0.severity == .error }.count
        let warnings = diagnostics.filter { $0.severity == .warning }.count
        FileHandle.standardError.write(Data("\(errors) error(s), \(warnings) warning(s)\n".utf8))
        if errors > 0 { throw ExitCode.failure }
    }

    static func summary(_ outline: Outline) -> String {
        let categories = outline.groups.reduce(0) { $0 + $1.categories.count }
        let unique = Set(outline.allTopics.map(\.path)).count
        return "Outline: \(outline.introduction.count) intro, \(outline.gettingStarted.count) getting started, \(categories) categories in \(outline.groups.count) groups, \(unique) unique topics"
    }
}

struct OutlineCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "outline",
        abstract: "Parse the SAC README outline, merge catalog.yml, and fail on any upstream topic that's in neither."
    )

    @OptionGroup var options: ContentOptions

    @Option(help: "Write the merged outline as JSON here.")
    var output: String?

    func run() throws {
        let (outline, diagnostics) = try options.buildOutline()
        print(ContentOptions.summary(outline))
        if let output {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try encoder.encode(outline).write(to: URL(filePath: output))
        }
        try options.report(diagnostics)
    }
}

struct BundleCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "bundle",
        abstract: "Build Content.bundle: articles, images and Swift sources, links rewritten and checked, plus manifest.json and search-index.json."
    )

    @OptionGroup var options: ContentOptions

    @Option(help: "Where to write the bundle. Replaced if it exists.")
    var output = "build/Content.bundle"

    func run() throws {
        var (outline, diagnostics) = try options.buildOutline()
        print(ContentOptions.summary(outline))
        guard !diagnostics.hasErrors else {
            try options.report(diagnostics)
            return
        }

        var bundler = Bundler(outline: outline, source: options.source, commit: upstreamCommit())
        let outputURL = URL(filePath: output, directoryHint: .isDirectory)
        let (manifest, bundleDiagnostics) = try bundler.build(output: outputURL)
        diagnostics += bundleDiagnostics
        outline = manifest.outline

        let code = manifest.topics.values.reduce(0) { $0 + $1.code.count }
        let assets = manifest.topics.values.reduce(0) { $0 + $1.assets.count }
        print("Bundle: \(manifest.topics.count) articles, \(code) Swift sources, \(assets) assets → \(output)")

        let size = SizeBudget.measure(outputURL)
        let budget = SizeBudget.default
        let breakdown = size.bytesByExtension.sorted { $0.value > $1.value }.prefix(4)
            .map { "\($0.key.isEmpty ? "other" : $0.key) \(SizeBudget.format($0.value))" }.joined(separator: ", ")
        print("Size: \(SizeBudget.format(size.totalBytes)) of \(SizeBudget.format(budget.maxTotalBytes)) budget (\(breakdown)); largest \(size.files.first.map { "\($0.path) \(SizeBudget.format($0.bytes))" } ?? "none")")
        diagnostics += budget.check(size)

        try options.report(diagnostics)
    }

    /// The pinned SAC commit, for the manifest and GitHub fallback links.
    private func upstreamCommit() -> String? {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/git")
        process.arguments = ["-C", options.upstream, "rev-parse", "HEAD"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        let sha = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return sha.isEmpty ? nil : sha
    }
}
