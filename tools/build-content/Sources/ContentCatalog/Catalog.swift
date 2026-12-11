import Foundation
import Yams

/// `content/catalog.yml`: only what SAC's README doesn't carry (docs/SPEC.md §6, step 3).
///
/// Every `icon` is an SF Symbol name. `build-content` checks them on macOS.
///
/// ```yaml
/// ignore:                       # upstream top-level folders that aren't topics
///   - Images
/// introduction: { title: Introduction, icon: book }       # section headers
/// gettingStarted: { title: Getting Started, icon: figure.walk }
/// groups:                       # keyed by group id (slug of the README ## heading)
///   the-algorithms: { title: Algorithms, icon: flowchart }
/// categories:                   # keyed by category id (slug of the README ### heading)
///   trees:
///     shortTitle: Trees
///     icon: tree
///     topics:                   # topics the README leaves out, appended in order
///       - path: AVL Tree
///         subsection: Basic sorts   # optional; created if missing
///   my-new-category:            # an id not in the README makes a new category
///     group: data-structures    # required for a new category
///     title: My New Category    # required for a new category
/// topics:                       # keyed by upstream path, applied wherever the topic appears
///   Binary Search:
///     shortTitle: Binary Search
///     tags: [search, sorted]
///     difficulty: beginner
///     complexity: { time: O(log n), space: O(1) }
///     related: [Linear Search]
///     hidden: true              # drop it from the outline everywhere
/// ```
public struct Catalog: Codable, Equatable, Sendable {
    public var ignore: [String]?
    public var introduction: SectionEntry?
    public var gettingStarted: SectionEntry?
    public var groups: [String: GroupEntry]?
    public var categories: [String: CategoryEntry]?
    public var topics: [String: TopicEntry]?

    public init(ignore: [String]? = nil, introduction: SectionEntry? = nil, gettingStarted: SectionEntry? = nil, groups: [String: GroupEntry]? = nil, categories: [String: CategoryEntry]? = nil, topics: [String: TopicEntry]? = nil) {
        self.ignore = ignore
        self.introduction = introduction
        self.gettingStarted = gettingStarted
        self.groups = groups
        self.categories = categories
        self.topics = topics
    }

    public struct SectionEntry: Codable, Equatable, Sendable {
        public var title: String?
        public var icon: String?

        public init(title: String? = nil, icon: String? = nil) {
            self.title = title
            self.icon = icon
        }
    }

    public struct GroupEntry: Codable, Equatable, Sendable {
        public var title: String?
        public var shortTitle: String?
        public var icon: String?

        public init(title: String? = nil, shortTitle: String? = nil, icon: String? = nil) {
            self.title = title
            self.shortTitle = shortTitle
            self.icon = icon
        }
    }

    public struct CategoryEntry: Codable, Equatable, Sendable {
        public var group: String?
        public var title: String?
        public var shortTitle: String?
        public var icon: String?
        public var hidden: Bool?
        public var topics: [AddedTopic]?

        public init(group: String? = nil, title: String? = nil, shortTitle: String? = nil, icon: String? = nil, hidden: Bool? = nil, topics: [AddedTopic]? = nil) {
            self.group = group
            self.title = title
            self.shortTitle = shortTitle
            self.icon = icon
            self.hidden = hidden
            self.topics = topics
        }
    }

    public struct AddedTopic: Codable, Equatable, Sendable {
        public var path: String
        public var title: String?
        public var subsection: String?

        public init(path: String, title: String? = nil, subsection: String? = nil) {
            self.path = path
            self.title = title
            self.subsection = subsection
        }
    }

    public struct TopicEntry: Codable, Equatable, Sendable {
        public var title: String?
        public var subtitle: String?
        public var shortTitle: String?
        public var icon: String?
        public var tags: [String]?
        public var difficulty: Difficulty?
        public var complexity: Complexity?
        public var related: [String]?
        public var hidden: Bool?

        public init(title: String? = nil, subtitle: String? = nil, shortTitle: String? = nil, icon: String? = nil, tags: [String]? = nil, difficulty: Difficulty? = nil, complexity: Complexity? = nil, related: [String]? = nil, hidden: Bool? = nil) {
            self.title = title
            self.subtitle = subtitle
            self.shortTitle = shortTitle
            self.icon = icon
            self.tags = tags
            self.difficulty = difficulty
            self.complexity = complexity
            self.related = related
            self.hidden = hidden
        }
    }

    public static func decode(yaml: String) throws -> Catalog {
        // An empty or comment-only file is an empty catalogue.
        guard try Yams.load(yaml: yaml) != nil else { return Catalog() }
        return try YAMLDecoder().decode(Catalog.self, from: yaml)
    }
}
