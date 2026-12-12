import Foundation

/// The app's read-only view of `Content.bundle`: the manifest, plus lookups by topic id.
public struct ContentLibrary: Sendable {
    public let bundleURL: URL
    public let manifest: Manifest
    private let topicsByID: [String: Topic]

    public var outline: Outline { manifest.outline }

    /// Loads `manifest.json` from a `Content.bundle` folder.
    public init(bundleURL: URL) throws {
        let manifestURL = bundleURL.appending(path: "manifest.json")
        let data: Data
        do {
            data = try Data(contentsOf: manifestURL)
        } catch {
            throw ContentLibraryError.missingManifest(manifestURL)
        }
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard manifest.format == Manifest.currentFormat else {
            throw ContentLibraryError.unsupportedFormat(manifest.format)
        }
        self.bundleURL = bundleURL
        self.manifest = manifest
        var topics: [String: Topic] = [:]
        for topic in manifest.outline.allTopics where topics[topic.id] == nil {
            topics[topic.id] = topic
        }
        self.topicsByID = topics
    }

    /// The `Content.bundle` the app's build phase copied into `bundle`.
    public static func bundled(in bundle: Bundle = .main) throws -> ContentLibrary {
        guard let url = bundle.url(forResource: "Content", withExtension: "bundle") else {
            throw ContentLibraryError.missingBundle
        }
        return try ContentLibrary(bundleURL: url)
    }

    public func topic(id: String) -> Topic? {
        topicsByID[id]
    }

    public func files(for id: String) -> TopicFiles? {
        manifest.topics[id]
    }

    /// The topic's rendered article (`<id>/index.html`).
    public func articleURL(for id: String) -> URL? {
        files(for: id).map { bundleURL.appending(path: $0.article) }
    }

    /// The Swift Algorithm Club licence text, for About/Credits.
    public var upstreamLicenseURL: URL? {
        manifest.upstream.licenseFile.map { bundleURL.appending(path: $0) }
    }
}

public enum ContentLibraryError: Error, Equatable, LocalizedError {
    case missingBundle
    case missingManifest(URL)
    case unsupportedFormat(Int)

    public var errorDescription: String? {
        switch self {
        case .missingBundle:
            "Content.bundle isn't in the app. The Build Content phase should have copied it."
        case .missingManifest(let url):
            "There's no manifest at \(url.path(percentEncoded: false))."
        case .unsupportedFormat(let format):
            "The content manifest is format \(format), but this app reads format \(Manifest.currentFormat)."
        }
    }
}
