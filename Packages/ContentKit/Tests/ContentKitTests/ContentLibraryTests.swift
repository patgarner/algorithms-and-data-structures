import Foundation
import Testing
@testable import ContentKit

struct ContentLibraryTests {
    func makeBundle(format: Int = Manifest.currentFormat) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "ContentLibraryTests-\(UUID().uuidString)/Content.bundle")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)

        let stack = Topic(path: "Stack", title: "Stack", subtitle: "Last-in, first-out!")
        var outline = Outline(gettingStarted: [stack])
        outline.groups = [ContentGroup(id: "data-structures", title: "Data Structures", categories: [
            ContentCategory(id: "queues", title: "Queues", subsections: [Subsection(topics: [stack])]),
        ])]
        var manifest = Manifest(
            upstream: UpstreamInfo(repository: "https://example.com", commit: "abc", license: "MIT", licenseFile: "LICENSE.txt"),
            outline: outline,
            topics: ["stack": TopicFiles(source: "Stack", article: "stack/index.html", code: ["stack/Stack.swift"], assets: [], credit: nil, corrected: false)]
        )
        manifest.format = format
        try JSONEncoder().encode(manifest).write(to: url.appending(path: "manifest.json"))
        return url
    }

    @Test func loadsAndLooksUpTopics() throws {
        let url = try makeBundle()
        let library = try ContentLibrary(bundleURL: url)
        #expect(library.topic(id: "stack")?.subtitle == "Last-in, first-out!")
        #expect(library.files(for: "stack")?.code == ["stack/Stack.swift"])
        #expect(library.articleURL(for: "stack") == url.appending(path: "stack/index.html"))
        #expect(library.upstreamLicenseURL == url.appending(path: "LICENSE.txt"))
        #expect(library.topic(id: "nope") == nil)
        #expect(library.outline.groups.first?.categories.first?.id == "queues")
    }

    @Test func rejectsOtherFormats() throws {
        let url = try makeBundle(format: 99)
        #expect(throws: ContentLibraryError.unsupportedFormat(99)) { try ContentLibrary(bundleURL: url) }
    }

    @Test func missingManifest() {
        let url = URL(filePath: "/nonexistent/Content.bundle")
        #expect(throws: ContentLibraryError.missingManifest(url.appending(path: "manifest.json"))) { try ContentLibrary(bundleURL: url) }
    }

    @Test func slugs() {
        #expect(Slug.make("Shortest Path (Unweighted)") == "shortest-path-unweighted")
        #expect(Topic(path: "Big-O Notation.markdown", title: "Big-O").id == "big-o-notation")
    }
}
