import Foundation

/// The URLs the article web view loads and follows.
///
/// Articles are served from `Content.bundle` through a custom scheme, `ads-content://bundle/<path>`,
/// so relative image links in `<id>/index.html` resolve inside the bundle and nothing touches the
/// network. The reader's own stylesheet lives in the app, not the bundle, under `/_reader/`.
public enum ContentURL {
    public static let scheme = "ads-content"
    static let host = "bundle"
    /// The path prefix for files the app ships itself, such as `article.css`.
    public static let readerDirectory = "_reader"

    /// What a URL in the content scheme points at.
    public enum Resource: Equatable, Sendable {
        /// A path inside `Content.bundle`.
        case content(String)
        /// A file name among the app's own reader resources.
        case reader(String)
    }

    /// `ads-content://bundle/<article>`, with an optional fragment to scroll to.
    public static func article(_ files: TopicFiles, fragment: String? = nil) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = "/" + files.article
        components.fragment = fragment
        // Every part above is valid, so this can't fail.
        return components.url!
    }

    /// The file a content-scheme URL names, or nil if it isn't ours or tries to climb out of the bundle.
    public static func resource(for url: URL) -> Resource? {
        guard url.scheme?.lowercased() == scheme, url.host()?.lowercased() == host else { return nil }
        var parts: [String] = []
        for part in url.path(percentEncoded: false).split(separator: "/") {
            switch part {
            case ".": continue
            case "..": return nil
            default: parts.append(String(part))
            }
        }
        guard let first = parts.first else { return nil }
        if first == readerDirectory {
            return parts.count == 2 ? .reader(parts[1]) : nil
        }
        return .content(parts.joined(separator: "/"))
    }
}

/// Where a link in an article goes, as the build tool wrote it (docs/SPEC.md §6).
public enum ArticleLink: Equatable, Sendable {
    /// `topic://<id>#fragment`: another article.
    case topic(id: String, fragment: String?)
    /// `code://<id>/<path>`: a Swift file or a folder of sources in a topic. An empty path means all of them.
    case code(topicID: String, path: String)
    /// A file in the content scheme: the article itself, an anchor in it, or an asset.
    case content(URL)
    /// A web or mail link, which opens outside the app.
    case external(URL)
    /// Anything else (`file:`, `javascript:` and so on), which is ignored.
    case unsupported(URL)

    public init(_ url: URL) {
        switch url.scheme?.lowercased() {
        case "topic":
            if let id = url.host(), !id.isEmpty {
                self = .topic(id: id, fragment: url.fragment(percentEncoded: false).flatMap { $0.isEmpty ? nil : $0 })
            } else {
                self = .unsupported(url)
            }
        case "code":
            if let id = url.host(), !id.isEmpty {
                var path = url.path(percentEncoded: false)
                if path.hasPrefix("/") { path.removeFirst() }
                self = .code(topicID: id, path: path)
            } else {
                self = .unsupported(url)
            }
        case ContentURL.scheme:
            self = .content(url)
        case "http", "https", "mailto":
            self = .external(url)
        default:
            self = .unsupported(url)
        }
    }
}
