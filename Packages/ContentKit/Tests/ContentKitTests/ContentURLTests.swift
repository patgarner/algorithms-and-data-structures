import Foundation
import Testing
@testable import ContentKit

struct ContentURLTests {
    let files = TopicFiles(source: "Binary Search", article: "binary-search/index.html", code: [], assets: [], credit: nil, corrected: false)

    @Test func articleURL() {
        #expect(ContentURL.article(files).absoluteString == "ads-content://bundle/binary-search/index.html")
        #expect(ContentURL.article(files, fragment: "the-code").absoluteString == "ads-content://bundle/binary-search/index.html#the-code")
    }

    @Test(arguments: [
        ("ads-content://bundle/binary-search/index.html", ContentURL.Resource.content("binary-search/index.html")),
        ("ads-content://bundle/binary-search/Images/Step%201.png", .content("binary-search/Images/Step 1.png")),
        ("ADS-CONTENT://Bundle/heap/./Images/a.png#x", .content("heap/Images/a.png")),
        ("ads-content://bundle/_reader/article.css", .reader("article.css")),
    ])
    func resolvesResources(url: String, expected: ContentURL.Resource) throws {
        #expect(ContentURL.resource(for: try #require(URL(string: url))) == expected)
    }

    @Test(arguments: [
        "ads-content://bundle/../secret",
        "ads-content://bundle/heap/../../secret",
        "ads-content://bundle/heap/%2E%2E/%2E%2E/secret",
        "ads-content://bundle/",
        "ads-content://bundle/_reader/nested/article.css",
        "ads-content://elsewhere/heap/index.html",
        "file:///etc/passwd",
        "https://bundle/heap/index.html",
    ])
    func rejectsEverythingElse(url: String) throws {
        #expect(ContentURL.resource(for: try #require(URL(string: url))) == nil)
    }
}

struct ArticleLinkTests {
    func link(_ string: String) throws -> ArticleLink {
        ArticleLink(try #require(URL(string: string)))
    }

    @Test func topics() throws {
        #expect(try link("topic://heap") == .topic(id: "heap", fragment: nil))
        #expect(try link("topic://heap#") == .topic(id: "heap", fragment: nil))
        #expect(try link("topic://heap#sift-down") == .topic(id: "heap", fragment: "sift-down"))
    }

    @Test func code() throws {
        #expect(try link("code://stack/Stack.swift") == .code(topicID: "stack", path: "Stack.swift"))
        #expect(try link("code://stack/Stack.playground/Sources/My%20Helpers.swift") == .code(topicID: "stack", path: "Stack.playground/Sources/My Helpers.swift"))
        #expect(try link("code://stack/") == .code(topicID: "stack", path: ""))
    }

    @Test func contentAndExternal() throws {
        let anchor = try #require(URL(string: "ads-content://bundle/heap/index.html#sift"))
        #expect(ArticleLink(anchor) == .content(anchor))
        let web = try #require(URL(string: "https://en.wikipedia.org/wiki/Heap_(data_structure)"))
        #expect(ArticleLink(web) == .external(web))
        let mail = try #require(URL(string: "mailto:someone@example.com"))
        #expect(ArticleLink(mail) == .external(mail))
    }

    @Test(arguments: ["file:///etc/hosts", "javascript:alert(1)", "topic://", "code:///Stack.swift", "about:blank"])
    func unsupported(url: String) throws {
        let url = try #require(URL(string: url))
        #expect(ArticleLink(url) == .unsupported(url))
    }
}
