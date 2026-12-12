import Foundation
import Testing
@testable import ContentKit

struct CreditsTests {
    func makeLibrary() throws -> ContentLibrary {
        let url = FileManager.default.temporaryDirectory.appending(path: "CreditsTests-\(UUID().uuidString)/Content.bundle")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)

        let topics = [
            Topic(path: "Trie", title: "Trie"),
            Topic(path: "AVL Tree", title: "AVL Tree"),
            Topic(path: "A-Star", title: "A*"),
            Topic(path: "Heap", title: "Heap"),
        ]
        // Heap appears twice in the outline, as topics shared between categories do.
        let outline = Outline(gettingStarted: topics + [topics[3]])
        func files(_ id: String, credit: String?, corrected: Bool = false) -> TopicFiles {
            TopicFiles(source: id, article: "\(id)/index.md", code: [], assets: [], credit: credit, corrected: corrected)
        }
        let manifest = Manifest(
            upstream: UpstreamInfo(repository: "https://example.com", commit: "abc", license: "MIT"),
            outline: outline,
            topics: [
                "trie": files("trie", credit: "Written by Christian Encarnacion"),
                "avl-tree": files("avl-tree", credit: "Written for Swift Algorithm Club by Mike Taghavi and Matthijs Hollemans", corrected: true),
                "a-star": files("a-star", credit: nil),
                "heap": files("heap", credit: "Written by Kevin Randrup and Matthijs Hollemans"),
            ]
        )
        try JSONEncoder().encode(manifest).write(to: url.appending(path: "manifest.json"))
        return try ContentLibrary(bundleURL: url)
    }

    @Test func creditsAreSortedOnceEachAndSkipMissingBylines() throws {
        let library = try makeLibrary()
        #expect(library.topicCredits.map(\.id) == ["avl-tree", "heap", "trie"])
        #expect(library.topicCredits.first?.corrected == true)
        #expect(library.uncreditedTopicCount == 1)
    }

    @Test func creditsMatchTitleOrAuthorIgnoringCaseAndAccents() throws {
        let credits = try makeLibrary().topicCredits
        #expect(credits.filter { $0.matches("hollemans") }.map(\.id) == ["avl-tree", "heap"])
        #expect(credits.filter { $0.matches("TRIE") }.map(\.id) == ["trie"])
        #expect(credits.filter { $0.matches("Encarnación") }.map(\.id) == ["trie"])
        #expect(credits.filter { $0.matches("  ") }.count == 3)
        #expect(credits.filter { $0.matches("nobody") }.isEmpty)
    }

    @Test func licenseTextReflowsParagraphsAndKeepsRules() {
        let text = """
        MIT License\r
        \r
        Copyright (c) 2020 Alexander Murphy <amurphy345@gmail.com>\r
        Copyright (c) 2026 Pat Garner\r
        \r
        Permission is hereby granted, free of charge, to any person obtaining a copy\r
        of this software.\r
        \r
        ---\r
        \r
        Article text, images and sample code bundled from the Swift Algorithm Club
        are MIT-licensed.

        """
        #expect(LicenseText.blocks(text) == [
            .paragraph("MIT License"),
            .paragraph("Copyright (c) 2020 Alexander Murphy <amurphy345@gmail.com>\nCopyright (c) 2026 Pat Garner"),
            .paragraph("Permission is hereby granted, free of charge, to any person obtaining a copy of this software."),
            .rule,
            .paragraph("Article text, images and sample code bundled from the Swift Algorithm Club are MIT-licensed."),
        ])
    }
}
