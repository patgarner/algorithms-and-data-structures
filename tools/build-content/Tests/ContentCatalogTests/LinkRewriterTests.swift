import Testing
@testable import ContentCatalog

struct LinkRewriterTests {
    func rewrite(_ markdown: String) -> String {
        LinkRewriter.rewrite(markdown) { raw, kind in
            raw.hasPrefix("http") ? nil : "\(kind == .image ? "IMG" : "LNK"):\(raw)"
        }
    }

    @Test func rewritesInlineLinksAndImagesOnly() {
        let source = """
        # Title

        See [the code](Stack.swift) and ![diagram](Images/a.png "A title").

        Keep [external](https://example.com) as is.
        """
        #expect(rewrite(source) == """
        # Title

        See [the code](LNK:Stack.swift) and ![diagram](IMG:Images/a.png "A title").

        Keep [external](https://example.com) as is.
        """)
    }

    @Test func leavesCodeAlone() {
        let source = """
        Inline `[UInt8](self.utf8)` and:

        ```swift
        let bytes = [UInt8](self.utf8)
        ```

        Then [a link](x.swift).
        """
        let output = rewrite(source)
        #expect(output.contains("`[UInt8](self.utf8)`"))
        #expect(output.contains("let bytes = [UInt8](self.utf8)"))
        #expect(output.contains("[a link](LNK:x.swift)"))
    }

    @Test func handlesParensAnglesAndNesting() {
        let source = """
        [SSSP](../Single-Source%20Shortest%20Paths%20(Weighted)/) and [spaced](<My File.swift>) and [![logo](Images/l.png)](../Stack/)
        """
        #expect(rewrite(source) == """
        [SSSP](LNK:../Single-Source%20Shortest%20Paths%20(Weighted)/) and [spaced](<LNK:My File.swift>) and [![logo](IMG:Images/l.png)](LNK:../Stack/)
        """)
    }

    @Test func wrapsReplacementsWithSpaces() {
        let output = LinkRewriter.rewrite("[x](a.swift)") { _, _ in "has space.swift" }
        #expect(output == "[x](<has space.swift>)")
    }

    @Test func rewritesHTMLAttributes() {
        let source = """
        <img src="Images/a.png" width="300"/>

        Text with <a href='../Heap/'>inline</a> HTML.
        """
        #expect(rewrite(source) == """
        <img src="IMG:Images/a.png" width="300"/>

        Text with <a href='LNK:../Heap/'>inline</a> HTML.
        """)
    }

    @Test func multibyteTextBeforeLinksKeepsOffsets() {
        let source = "Café — naïve [link](a.swift) ✓ ![i](b.png)"
        #expect(rewrite(source) == "Café — naïve [link](LNK:a.swift) ✓ ![i](IMG:b.png)")
    }
}
