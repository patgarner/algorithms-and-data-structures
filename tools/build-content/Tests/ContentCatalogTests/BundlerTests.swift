import Foundation
import Testing
@testable import ContentCatalog

/// A small upstream + overlay on disk, built in a temporary folder.
final class BundleFixture {
    let root: URL
    var upstream: URL { root.appending(path: "upstream") }
    var overlay: URL { root.appending(path: "overlay") }
    var output: URL { root.appending(path: "Content.bundle") }

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "BundlerTests-\(UUID().uuidString)")
        try write("upstream/README.markdown", """
        ## Important links

        [Big-O notation](Big-O%20Notation.markdown). Read this first.

        ## The algorithms

        ### Basics

        - [Stack](Stack/). Last-in, first-out!
        - [Heap](Heap/). A tree in an array.
        - [Segment Tree](Segment%20Tree/)
          - [Lazy Propagation](https://github.com/raywenderlich/swift-algorithm-club/tree/master/Segment%20Tree/LazyPropagation)
        """)
        try write("upstream/Big-O Notation.markdown", """
        # Big-O

        ![chart](Images/bigo.png)

        Compare with [the stack](Stack/).
        """)
        try write("upstream/Images/bigo.png", "png")
        try write("upstream/LICENSE.txt", "MIT License\n\nCopyright (c) 2016 Someone and contributors\n")
        try write("upstream/Stack/README.markdown", """
        # Stack

        ![push](Images/push.png) and <img src="Images/pop.png"/>

        See [the code](Stack.swift), [the playground](Stack.playground), [a heap](../Heap/),
        [heap section](../Heap/README.md#sift), [on GitHub](https://github.com/raywenderlich/swift-algorithm-club/tree/master/Heap),
        [the root README](../README.markdown) and [Big-O](../Big-O%20Notation.markdown).

        ![remote](https://example.com/remote.png)

        ```swift
        let bytes = [UInt8](self.utf8)
        ```

        *Written for Swift Algorithm Club by
        [Someone](https://github.com/someone)*
        """)
        try write("upstream/Stack/Stack.swift", "struct Stack {}")
        try write("upstream/Stack/Stack.playground/Contents.swift", "// playground")
        try write("upstream/Stack/Stack.playground/Sources/Helpers.swift", "// helpers")
        try write("upstream/Stack/Tests/StackTests.swift", "// tests")
        try write("upstream/Stack/Images/push.png", "png")
        try write("upstream/Stack/Images/pop.png", "png")
        try write("upstream/Heap/Readme.md", """
        # Heap

        ## Sift

        The old [broken link](../Nope/).

        """)
        try write("upstream/Heap/Heap.swift", "struct Heap {}")
        try write("upstream/Segment Tree/README.markdown", "# Segment Tree\n\nSee [lazy](LazyPropagation/).\n")
        try write("upstream/Segment Tree/SegmentTree.swift", "// segment")
        try write("upstream/Segment Tree/LazyPropagation/README.markdown", "# Lazy\n\n[parent](../)\n")
        try write("upstream/Segment Tree/LazyPropagation/Lazy.swift", "// lazy")

        // Overlay: fix the broken link with a patch, replace a source file.
        try write("overlay/Heap/Readme.md.patch", """
        --- a/Heap/Readme.md
        +++ b/Heap/Readme.md
        @@ -2,4 +2,4 @@

         ## Sift

        -The old [broken link](../Nope/).
        +The fixed [link](../Stack/).

        """)
        try write("overlay/Stack/Stack.swift", "struct Stack { /* corrected */ }")
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    func write(_ path: String, _ text: String) throws {
        let url = root.appending(path: path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ path: String) throws -> String {
        try String(contentsOf: output.appending(path: path), encoding: .utf8)
    }

    func build(overlay useOverlay: Bool = true) throws -> (Manifest, [Diagnostic]) {
        let source = ContentSource(upstream: upstream, overlay: useOverlay ? overlay : nil)
        let readme = String(decoding: try source.read("README.markdown"), as: UTF8.self)
        let (outline, outlineDiagnostics) = OutlineBuilder.build(readme: readme, catalog: Catalog(ignore: ["Images"]), upstream: try UpstreamTree(roots: source.roots))
        #expect(!outlineDiagnostics.hasErrors, "\(outlineDiagnostics)")
        var bundler = Bundler(outline: outline, source: source, commit: "abc123")
        return try bundler.build(output: output)
    }
}

struct BundlerTests {
    @Test func brokenUpstreamLinkFailsWithoutTheOverlay() throws {
        let fixture = try BundleFixture()
        let (_, diagnostics) = try fixture.build(overlay: false)
        #expect(diagnostics.contains { $0.severity == .error && $0.message == "Heap/Readme.md: broken link ../Nope/" })
    }

    @Test func overlayPatchAndReplacementApply() throws {
        let fixture = try BundleFixture()
        let (manifest, diagnostics) = try fixture.build()
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
        #expect(try fixture.read("heap/index.html").contains("The fixed <a href=\"topic://stack\">link</a>."))
        #expect(try fixture.read("stack/Stack.swift") == "struct Stack { /* corrected */ }")
        #expect(manifest.topics["heap"]?.corrected == true)
        #expect(manifest.topics["stack"]?.corrected == false)
    }

    @Test func articleLinksAreRewritten() throws {
        let fixture = try BundleFixture()
        let (_, diagnostics) = try fixture.build()
        let stack = try fixture.read("stack/index.html")
        #expect(stack.contains("<img src=\"Images/push.png\" alt=\"push\" loading=\"lazy\">"))
        #expect(stack.contains(#"<img src="Images/pop.png"/>"#))
        #expect(stack.contains("<a href=\"code://stack/Stack.swift\">the code</a>"))
        #expect(stack.contains("<a href=\"code://stack/Stack.playground\">the playground</a>"))
        #expect(stack.contains("<a href=\"topic://heap\">a heap</a>"))
        #expect(stack.contains("<a href=\"topic://heap#sift\">heap section</a>"))
        #expect(stack.contains("<a href=\"topic://heap\">on GitHub</a>"))
        #expect(stack.contains("<a href=\"topic://big-o-notation\">Big-O</a>"))
        #expect(stack.contains("<a href=\"https://github.com/kodecocodes/swift-algorithm-club/blob/abc123/README.markdown\">the root README</a>"))
        #expect(stack.contains("<img src=\"https://example.com/remote.png\" alt=\"remote\" loading=\"lazy\">"))
        // Inside a swift block, so highlighted; still not a link.
        #expect(stack.contains(#"<span class="tok-keyword">let</span> bytes = [<span class="tok-type">UInt8</span>](<span class="tok-keyword">self</span>.utf8)"#))
        #expect(diagnostics.contains { $0.severity == .warning && $0.message.contains("external image") })
        #expect(diagnostics.contains { $0.severity == .warning && $0.message.contains("\"README.markdown\", which isn't a topic") })
    }

    @Test func rootArticlesUseSharedAssets() throws {
        let fixture = try BundleFixture()
        let (manifest, _) = try fixture.build()
        let bigO = try fixture.read("big-o-notation/index.html")
        #expect(bigO.contains("<img src=\"../_shared/Images/bigo.png\" alt=\"chart\" loading=\"lazy\">"))
        #expect(bigO.contains("<a href=\"topic://stack\">the stack</a>"))
        #expect(try fixture.read("_shared/Images/bigo.png") == "png")
        #expect(manifest.topics["big-o-notation"]?.assets == ["_shared/Images/bigo.png"])
    }

    @Test func codeListsSkipTestsAndNestedTopics() throws {
        let fixture = try BundleFixture()
        let (manifest, _) = try fixture.build()
        #expect(manifest.topics["stack"]?.code == [
            "stack/Stack.swift",
            "stack/Stack.playground/Contents.swift",
            "stack/Stack.playground/Sources/Helpers.swift",
        ])
        #expect(manifest.topics["segment-tree"]?.code == ["segment-tree/SegmentTree.swift"])
        #expect(manifest.topics["segment-tree-lazypropagation"]?.code == ["segment-tree-lazypropagation/Lazy.swift"])
        #expect(try fixture.read("segment-tree/index.html").contains("<a href=\"topic://segment-tree-lazypropagation\">lazy</a>"))
        #expect(try fixture.read("segment-tree-lazypropagation/index.html").contains("<a href=\"topic://segment-tree\">parent</a>"))
        #expect(!FileManager.default.fileExists(atPath: fixture.output.appending(path: "stack/Tests").path(percentEncoded: false)))
    }

    @Test func manifestAndSearchIndex() throws {
        let fixture = try BundleFixture()
        let (manifest, _) = try fixture.build()
        #expect(manifest.upstream.commit == "abc123")
        #expect(manifest.topics["stack"]?.credit == "Written for Swift Algorithm Club by Someone")
        #expect(manifest.topics["stack"]?.assets == ["stack/Images/pop.png", "stack/Images/push.png"])

        let data = try Data(contentsOf: fixture.output.appending(path: "search-index.json"))
        let entries = try JSONDecoder().decode([SearchEntry].self, from: data)
        let stack = try #require(entries.first { $0.id == "stack" })
        #expect(stack.subtitle == "Last-in, first-out!")
        #expect(stack.text.contains("See the code, the playground, a heap"))
        #expect(!stack.text.contains("UInt8"))
    }

    @Test func upstreamLicenseShipsInTheBundle() throws {
        let fixture = try BundleFixture()
        let (manifest, diagnostics) = try fixture.build()
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
        #expect(manifest.upstream.licenseFile == "LICENSE.txt")
        #expect(try fixture.read("LICENSE.txt").contains("Copyright (c) 2016 Someone and contributors"))
    }

    @Test func missingLicenseFails() throws {
        let fixture = try BundleFixture()
        try FileManager.default.removeItem(at: fixture.upstream.appending(path: "LICENSE.txt"))
        let (manifest, diagnostics) = try fixture.build()
        #expect(manifest.upstream.licenseFile == nil)
        #expect(diagnostics.contains { $0.severity == .error && $0.message.hasPrefix("LICENSE.txt is missing") })
    }
}

struct BundlerPathTests {
    @Test func normalize() {
        #expect(Bundler.normalize("Stack/../Heap/./Heap.swift") == "Heap/Heap.swift")
        #expect(Bundler.normalize("../outside") == nil)
        #expect(Bundler.normalize("Stack/") == "Stack")
    }

    @Test func testPaths() {
        #expect(Bundler.isTestPath("Trie/TrieTests/TrieTests.swift"))
        #expect(Bundler.isTestPath("Stack/Tests/StackTests.swift"))
        #expect(Bundler.isTestPath("Trie/TrieUITests/X.swift"))
        #expect(!Bundler.isTestPath("Stack/Stack.playground/Sources/Stack.swift"))
    }

    @Test func creditWithCRLFIsJustTheByline() {
        let article = "# AVL\r\n\r\nA long article.\r\nMore of it.\r\n\r\n*Written for Swift Algorithm Club by Mike and Matthijs*\r\n"
        #expect(Bundler.credit(in: article) == "Written for Swift Algorithm Club by Mike and Matthijs")
    }

    @Test func creditDropsHTMLBreaks() {
        let article = "# Fizz Buzz\n\n*Originally written by Chris Pilcher<br> Updated by Lance Rettberg*\n"
        #expect(Bundler.credit(in: article) == "Originally written by Chris Pilcher. Updated by Lance Rettberg")
        #expect(Bundler.credit(in: "*Written by A.<br/>Updated by B*") == "Written by A. Updated by B")
    }
}
