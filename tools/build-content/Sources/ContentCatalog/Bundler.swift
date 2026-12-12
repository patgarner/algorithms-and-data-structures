import Foundation
import Markdown

/// Builds `Content.bundle` from the merged outline (docs/SPEC.md §6, step 4).
///
/// Layout:
/// ```
/// Content.bundle/
///   manifest.json             outline + per-topic files (Manifest)
///   LICENSE.txt               the upstream MIT licence, which must ship with the content
///   search-index.json         [SearchEntry]
///   <id>/index.html           the topic's article, links rewritten and rendered by ArticleRenderer
///   <id>/<upstream path>      its images and Swift sources, at their upstream paths inside the topic folder
///   _shared/<upstream path>   files no topic owns (the root Images/ the intro articles use)
/// ```
///
/// Links in articles become:
/// - another topic, or its README → `topic://<id>#fragment`
/// - a `.swift` file or a folder of sources (a playground) → `code://<id>/<path in topic>`
/// - an image or other local file → a relative path to its copy in the bundle
/// - a local markdown file or folder that isn't a topic → its page on GitHub at the pinned commit, with a warning
/// - external URLs stay as they are. External images are warnings, because they won't load offline.
///
/// A local link or image that doesn't exist, or a topic with no article, is an error.
public struct Bundler {
    public static let repository = "https://github.com/kodecocodes/swift-algorithm-club"
    /// SAC's licence file, copied to the bundle root under the same name.
    public static let licenseFile = "LICENSE.txt"

    let outline: Outline
    let source: ContentSource
    let commit: String?

    private var diagnostics: [Diagnostic] = []
    /// Folder topics, longest path first, so nested topics (`Segment Tree/LazyPropagation`) win.
    private let folderTopics: [(folder: String, id: String)]
    private let topicIDByPath: [String: String]
    private var filesToCopy = Set<String>()
    private var codeByTopic: [String: Set<String>] = [:]

    public init(outline: Outline, source: ContentSource, commit: String?) {
        self.outline = outline
        self.source = source
        self.commit = commit
        var ids: [String: String] = [:]
        var folders: [(String, String)] = []
        for topic in outline.allTopics where ids[topic.path] == nil {
            ids[topic.path] = topic.id
            if source.isDirectory(topic.path) { folders.append((topic.path, topic.id)) }
        }
        topicIDByPath = ids
        folderTopics = folders.sorted { $0.0.count > $1.0.count }
    }

    /// Writes the bundle to `output`, replacing whatever is there. Returns the manifest and diagnostics;
    /// on errors the bundle is still written, so it can be inspected, but the caller should fail.
    public mutating func build(output: URL) throws -> (Manifest, [Diagnostic]) {
        let fileManager = FileManager.default
        try? fileManager.removeItem(at: output)
        try fileManager.createDirectory(at: output, withIntermediateDirectories: true)

        var seenIDs: [String: String] = [:]
        var uniqueTopics: [Topic] = []
        for topic in outline.allTopics where seenIDs[topic.id] != topic.path {
            if let other = seenIDs[topic.id] {
                diagnostics.append(.error("Topics \"\(other)\" and \"\(topic.path)\" have the same id \"\(topic.id)\""))
                continue
            }
            seenIDs[topic.id] = topic.path
            uniqueTopics.append(topic)
        }

        for (folder, id) in folderTopics {
            let defaults = source.files(under: folder).filter { $0.hasSuffix(".swift") && owner(of: $0)?.id == id && !Self.isTestPath($0) }
            codeByTopic[id, default: []].formUnion(defaults)
        }

        var articles: [String: (path: String, text: String, credit: String?, corrected: Bool)] = [:]
        var assetsByTopic: [String: Set<String>] = [:]
        var search: [SearchEntry] = []

        for topic in uniqueTopics {
            let articlePath: String
            if source.isDirectory(topic.path) {
                guard let readme = source.readme(in: topic.path) else {
                    diagnostics.append(.error("Topic \"\(topic.path)\" has no README. Add one in the overlay, or hide the topic in catalog.yml"))
                    continue
                }
                articlePath = readme
            } else {
                articlePath = topic.path
            }

            let original = String(decoding: try source.read(articlePath), as: UTF8.self)
            guard !original.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                diagnostics.append(.error("\(articlePath) is empty"))
                continue
            }

            let articleDir = Self.parent(of: articlePath)
            var assets = Set<String>()
            let rewritten = LinkRewriter.rewrite(original) { raw, kind in
                resolve(raw, kind: kind, articlePath: articlePath, articleDir: articleDir, topicID: topic.id, assets: &assets)
            }
            assetsByTopic[topic.id] = assets
            filesToCopy.formUnion(assets)

            let articleURL = output.appending(path: Self.articlePath(topic.id))
            try fileManager.createDirectory(at: articleURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(ArticleRenderer.document(title: topic.title, markdown: rewritten).utf8).write(to: articleURL)

            articles[topic.id] = (articlePath, rewritten, Self.credit(in: original), source.isOverridden(articlePath))
            search.append(SearchEntry(id: topic.id, title: topic.title, subtitle: topic.subtitle, tags: topic.tags, text: Self.searchText(original)))
        }

        for code in codeByTopic.values { filesToCopy.formUnion(code) }
        for path in filesToCopy.sorted() {
            let destination = output.appending(path: bundlePath(path))
            try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try source.read(path).write(to: destination)
        }

        var topics: [String: TopicFiles] = [:]
        for topic in uniqueTopics {
            guard let article = articles[topic.id] else { continue }
            let code = (codeByTopic[topic.id] ?? []).sorted(by: Self.codeOrder).map(bundlePath)
            let assets = (assetsByTopic[topic.id] ?? []).sorted().map(bundlePath)
            topics[topic.id] = TopicFiles(source: topic.path, article: Self.articlePath(topic.id), code: code, assets: assets, credit: article.credit, corrected: article.corrected)
        }

        // MIT requires the copyright and permission notice in every copy, so the bundle can't ship without it.
        var licenseFile: String?
        if source.exists(Self.licenseFile) {
            try source.read(Self.licenseFile).write(to: output.appending(path: Self.licenseFile))
            licenseFile = Self.licenseFile
        } else {
            diagnostics.append(.error("\(Self.licenseFile) is missing. The MIT notice must ship with the content"))
        }

        let manifest = Manifest(
            upstream: UpstreamInfo(repository: Self.repository, commit: commit, license: "MIT", licenseFile: licenseFile),
            outline: outline,
            topics: topics
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(manifest).write(to: output.appending(path: "manifest.json"))
        try encoder.encode(search).write(to: output.appending(path: "search-index.json"))

        return (manifest, diagnostics)
    }

    // MARK: - Links

    private mutating func resolve(_ raw: String, kind: LinkRewriter.Kind, articlePath: String, articleDir: String, topicID: String, assets: inout Set<String>) -> String? {
        var destination = raw.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\\", with: "")
        if destination.isEmpty || destination.hasPrefix("#") { return nil }

        var fragment = ""
        if let hash = destination.firstIndex(of: "#") {
            fragment = String(destination[hash...])
            destination = String(destination[..<hash])
        }

        let path: String
        if destination.contains("://") || destination.hasPrefix("mailto:") {
            guard destination.hasPrefix("http"), let local = LinkTarget.upstreamPath(destination) else {
                if kind == .image {
                    diagnostics.append(.warning("\(articlePath): external image won't load offline: \(raw)"))
                }
                return nil
            }
            path = local
        } else {
            let decoded = destination.removingPercentEncoding ?? destination
            let joined = decoded.hasPrefix("/") ? decoded : (articleDir.isEmpty ? decoded : articleDir + "/" + decoded)
            guard let normalized = Self.normalize(joined) else {
                diagnostics.append(.error("\(articlePath): \(kind == .image ? "image" : "link") leaves the content root: \(raw)"))
                return nil
            }
            path = normalized
        }

        if let id = topicIDByPath[path] {
            return "topic://\(id)\(fragment)"
        }
        if let (id, rel) = owner(of: path), Self.isReadme(rel), topicIDByPath[Self.parent(of: path)] == id {
            return "topic://\(id)\(fragment)"
        }
        if path.isEmpty {
            return githubURL(for: path, warning: "\(articlePath): links to the SAC repo root")
        }
        guard source.exists(path) else {
            diagnostics.append(.error("\(articlePath): \(kind == .image ? "missing image" : "broken link") \(raw)"))
            return nil
        }

        if kind == .image {
            assets.insert(path)
            return relativeLink(from: topicID, to: bundlePath(path)) + fragment
        }

        if source.isDirectory(path) || path.hasSuffix(".swift") {
            guard let (ownerID, rel) = owner(of: path) else {
                return githubURL(for: path, warning: "\(articlePath): links to \"\(path)\", which isn't a topic")
            }
            let files = source.isDirectory(path) ? source.files(under: path).filter { $0.hasSuffix(".swift") && owner(of: $0)?.id == ownerID } : [path]
            guard !files.isEmpty else {
                return githubURL(for: path, warning: "\(articlePath): links to folder \"\(path)\", which has no Swift sources")
            }
            codeByTopic[ownerID, default: []].formUnion(files)
            return "code://\(ownerID)/\(Self.encode(rel))"
        }

        let lower = path.lowercased()
        if lower.hasSuffix(".md") || lower.hasSuffix(".markdown") {
            return githubURL(for: path, warning: "\(articlePath): links to \"\(path)\", which isn't a topic")
        }
        assets.insert(path)
        return relativeLink(from: topicID, to: bundlePath(path)) + fragment
    }

    private mutating func githubURL(for path: String, warning: String) -> String {
        diagnostics.append(.warning(warning + ". Linking to GitHub instead"))
        let ref = commit ?? "master"
        return path.isEmpty ? "\(Self.repository)/tree/\(ref)" : "\(Self.repository)/blob/\(ref)/\(Self.encode(path))"
    }

    // MARK: - Paths

    static func articlePath(_ id: String) -> String {
        "\(id)/index.html"
    }

    /// The folder topic that owns `path`, and the path inside it.
    func owner(of path: String) -> (id: String, rel: String)? {
        for (folder, id) in folderTopics where path == folder || path.hasPrefix(folder + "/") {
            return (id, path == folder ? "" : String(path.dropFirst(folder.count + 1)))
        }
        return nil
    }

    func bundlePath(_ path: String) -> String {
        if let (id, rel) = owner(of: path) { return "\(id)/\(rel)" }
        return "_shared/\(path)"
    }

    private func relativeLink(from topicID: String, to bundlePath: String) -> String {
        let prefix = topicID + "/"
        return Self.encode(bundlePath.hasPrefix(prefix) ? String(bundlePath.dropFirst(prefix.count)) : "../" + bundlePath)
    }

    static func encode(_ path: String) -> String {
        path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
    }

    static func parent(of path: String) -> String {
        guard let slash = path.lastIndex(of: "/") else { return "" }
        return String(path[..<slash])
    }

    /// Resolves `.` and `..`. Returns nil if the path climbs out of the root.
    static func normalize(_ path: String) -> String? {
        var parts: [Substring] = []
        for part in path.split(separator: "/", omittingEmptySubsequences: true) {
            switch part {
            case ".": continue
            case "..":
                guard !parts.isEmpty else { return nil }
                parts.removeLast()
            default: parts.append(part)
            }
        }
        return parts.joined(separator: "/")
    }

    static func isReadme(_ name: String) -> Bool {
        let lower = name.lowercased()
        return lower == "readme.markdown" || lower == "readme.md"
    }

    /// Test targets aren't shown in the Code view unless an article links to them.
    static func isTestPath(_ path: String) -> Bool {
        path.split(separator: "/").dropLast().contains { part in
            part == "Test" || part.hasSuffix("Tests") || part.hasSuffix(".xcodeproj") || part.hasSuffix(".xcworkspace")
        }
    }

    /// Shallow files first (the main implementation), then playground and other sources.
    static func codeOrder(_ a: String, _ b: String) -> Bool {
        let depthA = a.split(separator: "/").count, depthB = b.split(separator: "/").count
        return depthA != depthB ? depthA < depthB : a.localizedStandardCompare(b) == .orderedAscending
    }

    // MARK: - Text

    /// The last "Written … by …" paragraph near the end, as plain text. Bylines often wrap the
    /// name onto the next line, so this works on whole paragraphs. Some articles have CRLF line
    /// endings (AVL Tree), and some break the byline with `<br>` (Fizz Buzz).
    static func credit(in markdown: String) -> String? {
        let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        let paragraphs = lines.split { $0.trimmingCharacters(in: .whitespaces).isEmpty }.suffix(8)
        guard let paragraph = paragraphs.last(where: { lines in
            let joined = lines.joined(separator: " ")
            return joined.range(of: "written", options: .caseInsensitive) != nil && joined.range(of: " by", options: .caseInsensitive) != nil
        }) else {
            return nil
        }
        var text = paragraph.joined(separator: " ")
        if let link = try? Regex(#"\[([^\]]*)\]\([^)]*\)"#) {
            text = text.replacing(link) { String($0.output[1].substring ?? "") }
        }
        // A <br> separates clauses ("Originally written by A<br> Updated by B"), so it ends a sentence.
        if let lineBreak = try? Regex(#"\s*<br\s*/?>\s*"#).ignoresCase() {
            var parts = text.split(separator: lineBreak).map { $0.trimmingCharacters(in: .whitespaces) }
            for index in parts.indices.dropLast() where !(parts[index].last.map { ".,;:!?".contains($0) } ?? true) {
                parts[index] += "."
            }
            text = parts.joined(separator: " ")
        }
        if let tag = try? Regex(#"<[^>]+>"#) {
            text = text.replacing(tag, with: " ")
        }
        text = text.replacingOccurrences(of: "*", with: "").replacingOccurrences(of: "_", with: " ")
        let collapsed = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return collapsed.isEmpty ? nil : collapsed
    }

    /// The article's prose as plain text, without code blocks or inline code.
    static func searchText(_ markdown: String) -> String {
        var collector = TextCollector()
        collector.visit(Document(parsing: markdown, options: [.disableSmartOpts]))
        return collector.text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private struct TextCollector: MarkupWalker {
        var text = ""

        mutating func visitText(_ text: Markdown.Text) {
            self.text += text.string
        }

        mutating func visitSoftBreak(_ softBreak: SoftBreak) { text += " " }
        mutating func visitLineBreak(_ lineBreak: LineBreak) { text += " " }
        mutating func visitParagraph(_ paragraph: Paragraph) {
            descendInto(paragraph)
            text += " "
        }

        mutating func visitHeading(_ heading: Heading) {
            descendInto(heading)
            text += " "
        }

        mutating func visitTableCell(_ cell: Table.Cell) {
            descendInto(cell)
            text += " "
        }

        mutating func visitCodeBlock(_ codeBlock: CodeBlock) {}
        mutating func visitInlineCode(_ inlineCode: InlineCode) {}
        mutating func visitHTMLBlock(_ html: HTMLBlock) {}
        mutating func visitInlineHTML(_ inlineHTML: InlineHTML) {}
    }
}
