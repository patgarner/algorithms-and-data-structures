import Foundation

/// The merged table of contents: SAC's README outline with `catalog.yml` applied.
///
/// Order is meaningful everywhere: it is the order the app shows.
public struct Outline: Codable, Equatable, Sendable {
    /// From README "Important links": the root-level intro articles.
    public var introduction: [Topic]
    /// From README "Where to start?".
    public var gettingStarted: [Topic]
    /// From README `##` sections that contain topics ("The algorithms", "Data structures", "Puzzles").
    public var groups: [Group]

    public init(introduction: [Topic] = [], gettingStarted: [Topic] = [], groups: [Group] = []) {
        self.introduction = introduction
        self.gettingStarted = gettingStarted
        self.groups = groups
    }

    /// Every topic in outline order, including repeats (a topic can appear in Getting Started and a category).
    public var allTopics: [Topic] {
        introduction + gettingStarted + groups.flatMap { $0.categories.flatMap { $0.subsections.flatMap(\.topics) } }
    }
}

public struct Group: Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var categories: [Category]

    public init(id: String, title: String, categories: [Category] = []) {
        self.id = id
        self.title = title
        self.categories = categories
    }
}

public struct Category: Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var shortTitle: String?
    public var icon: String?
    /// Sorting is the only README category with subsections ("Basic sorts:", …). Other categories
    /// have one untitled subsection.
    public var subsections: [Subsection]

    public init(id: String, title: String, shortTitle: String? = nil, icon: String? = nil, subsections: [Subsection] = []) {
        self.id = id
        self.title = title
        self.shortTitle = shortTitle
        self.icon = icon
        self.subsections = subsections
    }
}

public struct Subsection: Codable, Equatable, Sendable {
    public var title: String?
    public var topics: [Topic]

    public init(title: String? = nil, topics: [Topic] = []) {
        self.title = title
        self.topics = topics
    }
}

public struct Topic: Codable, Equatable, Sendable {
    /// Stable identifier used for bundle paths and `topic://` links: a slug of `path`.
    public var id: String
    /// Path relative to the upstream root: a topic folder (`Binary Search`), a nested folder
    /// (`Segment Tree/LazyPropagation`) or a root article (`Big-O Notation.markdown`).
    public var path: String
    public var title: String
    public var subtitle: String?
    public var shortTitle: String?
    public var tags: [String]?
    public var difficulty: Difficulty?
    public var complexity: Complexity?
    /// Upstream paths of related topics.
    public var related: [String]?

    public init(path: String, title: String, subtitle: String? = nil) {
        self.id = Slug.make(path)
        self.path = path
        self.title = title
        self.subtitle = subtitle
    }
}

public enum Difficulty: String, Codable, Sendable {
    case beginner, intermediate, advanced
}

public struct Complexity: Codable, Equatable, Sendable {
    public var time: String?
    public var space: String?

    public init(time: String? = nil, space: String? = nil) {
        self.time = time
        self.space = space
    }
}

public enum Slug {
    /// `"Shortest Path (Unweighted)"` → `"shortest-path-unweighted"`; a `.markdown` extension is dropped.
    public static func make(_ text: String) -> String {
        var base = text
        if base.hasSuffix(".markdown") { base.removeLast(".markdown".count) }
        var slug = ""
        var pendingDash = false
        for scalar in base.lowercased().unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar), scalar.isASCII {
                if pendingDash, !slug.isEmpty { slug.append("-") }
                pendingDash = false
                slug.unicodeScalars.append(scalar)
            } else {
                pendingDash = true
            }
        }
        return slug
    }
}
