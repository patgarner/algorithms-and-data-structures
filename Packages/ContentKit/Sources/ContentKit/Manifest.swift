/// `Content.bundle/manifest.json`: everything the app needs to navigate the bundle.
public struct Manifest: Codable, Equatable, Sendable {
    /// 2: articles are rendered HTML (`<id>/index.html`), not markdown.
    public static let currentFormat = 2

    public var format: Int
    public var upstream: UpstreamInfo
    public var outline: Outline
    /// Keyed by topic id.
    public var topics: [String: TopicFiles]

    public init(upstream: UpstreamInfo, outline: Outline, topics: [String: TopicFiles]) {
        self.format = Self.currentFormat
        self.upstream = upstream
        self.outline = outline
        self.topics = topics
    }
}

public struct UpstreamInfo: Codable, Equatable, Sendable {
    public var repository: String
    public var commit: String?
    public var license: String
    /// Bundle-relative path of the upstream licence text (`LICENSE.txt`), which MIT requires to ship with the content.
    public var licenseFile: String?

    public init(repository: String, commit: String?, license: String, licenseFile: String? = nil) {
        self.repository = repository
        self.commit = commit
        self.license = license
        self.licenseFile = licenseFile
    }
}

/// Bundle-relative paths for one topic.
public struct TopicFiles: Codable, Equatable, Sendable {
    /// Upstream path the topic came from.
    public var source: String
    /// The article, rendered to HTML with its links rewritten: `<id>/index.html`.
    public var article: String
    /// Swift sources for the Code view, in display order. `code://<id>/<path>` links point at these,
    /// minus the `<id>/` prefix.
    public var code: [String]
    /// Images and other files the article references.
    public var assets: [String]
    /// The article's own byline ("Written for Swift Algorithm Club by …"), for credits.
    public var credit: String?
    /// True when the overlay changed the article.
    public var corrected: Bool

    public init(source: String, article: String, code: [String], assets: [String], credit: String?, corrected: Bool) {
        self.source = source
        self.article = article
        self.code = code
        self.assets = assets
        self.credit = credit
        self.corrected = corrected
    }
}

/// One row of `Content.bundle/search-index.json`. The app builds its in-memory index from these.
public struct SearchEntry: Codable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var subtitle: String?
    public var tags: [String]?
    /// The article's prose as plain text, with code blocks left out.
    public var text: String

    public init(id: String, title: String, subtitle: String?, tags: [String]?, text: String) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.tags = tags
        self.text = text
    }
}
