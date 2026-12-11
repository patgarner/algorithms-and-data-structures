import Foundation
import Markdown

/// Turns SAC's top-level `README.markdown` into an `Outline` (docs/SPEC.md §6, step 2).
///
/// - "Important links" paragraphs that start with a link → `introduction`. The text after the link is the subtitle.
///   Links into `.github/` ("How to contribute") are left out on purpose.
/// - "Where to start?" list → `gettingStarted`.
/// - Any other `##` starts a group. Each `###` under it is a category. A `##` with a list and no `###`
///   (Puzzles) becomes a group with one category of the same name.
/// - A paragraph ending in `:` inside a category ("Basic sorts:") titles the next list as a subsection.
/// - Each list item's links are topics. The text after a single link is its subtitle. Items with no
///   link ("kd-Tree") are unwritten placeholders and are reported as notes. Nested lists are flattened.
///
/// The parser doesn't touch the file system. `OutlineBuilder` checks that the paths exist.
public enum OutlineParser {
    public static func parse(_ markdown: String) -> (Outline, [Diagnostic]) {
        var state = State()
        // No smart quotes: keep the source text, so catalog.yml can match subsection titles as typed.
        for block in Document(parsing: markdown, options: [.disableSmartOpts]).children {
            state.visit(block)
        }
        state.outline.groups.removeAll { $0.categories.isEmpty }
        return (state.outline, state.diagnostics)
    }

    private enum Mode {
        case preamble, introduction, gettingStarted, group
    }

    private struct State {
        var outline = Outline()
        var diagnostics: [Diagnostic] = []
        var mode = Mode.preamble
        var pendingSubsectionTitle: String?

        mutating func visit(_ block: Markup) {
            switch block {
            case let heading as Heading:
                visit(heading)
            case let paragraph as Paragraph:
                visit(paragraph)
            case let list as ListItemContainer:
                visit(list)
            default:
                break
            }
        }

        mutating func visit(_ heading: Heading) {
            let title = heading.plainText.trimmingCharacters(in: .whitespaces)
            switch heading.level {
            case 2:
                pendingSubsectionTitle = nil
                let key = title.lowercased()
                if key.contains("important links") {
                    mode = .introduction
                } else if key.contains("where to start") {
                    mode = .gettingStarted
                } else {
                    mode = .group
                    outline.groups.append(ContentGroup(id: Slug.make(title), title: title))
                }
            case 3:
                pendingSubsectionTitle = nil
                guard mode == .group, !outline.groups.isEmpty else {
                    diagnostics.append(.warning("README: ignoring ### \(title) outside a ## group"))
                    return
                }
                outline.groups[outline.groups.count - 1].categories.append(ContentCategory(id: Slug.make(title), title: title))
            default:
                break
            }
        }

        mutating func visit(_ paragraph: Paragraph) {
            switch mode {
            case .introduction:
                let inlines = Array(paragraph.inlineChildren)
                guard let link = inlines.first as? Link else { return }
                guard let path = LinkTarget.upstreamPath(link.destination) else {
                    if !(link.destination ?? "").contains(".github/") {
                        diagnostics.append(.note("README: skipping external intro link \(link.destination ?? "")"))
                    }
                    return
                }
                let subtitle = Self.text(after: 0, in: inlines)
                outline.introduction.append(Topic(path: path, title: link.plainText, subtitle: subtitle))
            case .group:
                let text = paragraph.plainText.trimmingCharacters(in: .whitespacesAndNewlines)
                if text.hasSuffix(":"), text.count <= 80, hasCategory {
                    pendingSubsectionTitle = String(text.dropLast()).trimmingCharacters(in: .whitespaces)
                }
            case .preamble, .gettingStarted:
                break
            }
        }

        mutating func visit(_ list: ListItemContainer) {
            switch mode {
            case .gettingStarted:
                outline.gettingStarted += topics(in: list)
            case .group:
                let topics = topics(in: list)
                appendToCurrentCategory(topics)
            case .preamble, .introduction:
                break
            }
        }

        var hasCategory: Bool {
            !(outline.groups.last?.categories.isEmpty ?? true)
        }

        mutating func appendToCurrentCategory(_ topics: [Topic]) {
            guard var group = outline.groups.popLast() else { return }
            if group.categories.isEmpty {
                // A ## with a list straight under it (Puzzles): one category named after the group.
                group.categories.append(ContentCategory(id: group.id, title: group.title))
            }
            var category = group.categories.removeLast()
            if let title = pendingSubsectionTitle {
                category.subsections.append(Subsection(title: title, topics: topics))
                pendingSubsectionTitle = nil
            } else if let last = category.subsections.last, last.title == nil {
                category.subsections[category.subsections.count - 1].topics += topics
            } else {
                category.subsections.append(Subsection(topics: topics))
            }
            group.categories.append(category)
            outline.groups.append(group)
        }

        mutating func topics(in list: ListItemContainer) -> [Topic] {
            var result: [Topic] = []
            for item in list.listItems {
                for child in item.children {
                    if let paragraph = child as? Paragraph {
                        result += topics(in: paragraph)
                    } else if let nested = child as? ListItemContainer {
                        result += topics(in: nested)
                    }
                }
            }
            return result
        }

        mutating func topics(in paragraph: Paragraph) -> [Topic] {
            let inlines = Array(paragraph.inlineChildren)
            let linkIndices = inlines.indices.filter { inlines[$0] is Link }
            guard !linkIndices.isEmpty else {
                let title = paragraph.plainText.trimmingCharacters(in: .whitespacesAndNewlines)
                diagnostics.append(.note("README: \"\(title)\" has no article upstream (placeholder)"))
                return []
            }
            var topics: [Topic] = []
            for index in linkIndices {
                guard let link = inlines[index] as? Link else { continue }
                guard let path = LinkTarget.upstreamPath(link.destination) else {
                    diagnostics.append(.warning("README: skipping external topic link \(link.destination ?? "")"))
                    continue
                }
                let subtitle = linkIndices.count == 1 ? Self.text(after: index, in: inlines) : nil
                topics.append(Topic(path: path, title: link.plainText, subtitle: subtitle))
            }
            return topics
        }

        /// Plain text after the link at `index`, trimmed of the ". " that joins it to the link.
        static func text(after index: Int, in inlines: [InlineMarkup]) -> String? {
            let rest = inlines[(index + 1)...].map { $0 is SoftBreak ? " " : $0.plainText }.joined()
            let trimmed = rest.drop { ".:,;-–— \t\n".contains($0) }.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
    }
}

/// Resolves a README link destination to a path inside the upstream checkout.
public enum LinkTarget {
    private static let repoURLPrefixes = [
        "https://github.com/raywenderlich/swift-algorithm-club/",
        "https://github.com/kodecocodes/swift-algorithm-club/",
    ]

    /// `"Binary%20Search/"` → `"Binary Search"`. Links into this repo on GitHub (`…/tree/master/Segment%20Tree/LazyPropagation`)
    /// map to their local path. Returns nil for other external links and anything under `.github/`.
    public static func upstreamPath(_ destination: String?) -> String? {
        guard var path = destination?.trimmingCharacters(in: .whitespaces), !path.isEmpty else { return nil }
        if path.hasPrefix("http://") || path.hasPrefix("https://") {
            guard let prefix = repoURLPrefixes.first(where: { path.hasPrefix($0) }) else { return nil }
            path.removeFirst(prefix.count)
            // tree/master/… or blob/master/…
            let parts = path.split(separator: "/", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3, parts[0] == "tree" || parts[0] == "blob" else { return nil }
            path = String(parts[2])
        }
        path = path.removingPercentEncoding ?? path
        while path.hasPrefix("./") { path.removeFirst(2) }
        while path.hasPrefix("/") { path.removeFirst() }
        while path.hasSuffix("/") { path.removeLast() }
        guard !path.isEmpty, !path.hasPrefix(".") else { return nil }
        return path
    }
}
