import Testing
@testable import ContentCatalog

struct ArticleRendererTests {
    @Test func escapesTextAndCode() {
        let html = ArticleRenderer.body("""
        If a < b & c > d, see `Array<Int>`.

        ```Swift
        let x: Array<Int> = [1] && true
        ```
        """)
        #expect(html.contains("<p>If a &lt; b &amp; c &gt; d, see "))
        #expect(html.contains("<code>Array&lt;Int&gt;</code>"))
        #expect(html.contains(#"<pre><code class="language-swift"><span class="tok-keyword">let</span> x: <span class="tok-type">Array</span>&lt;<span class="tok-type">Int</span>&gt; = [<span class="tok-number">1</span>] &amp;&amp; <span class="tok-keyword">true</span>"#))
    }

    @Test func onlySwiftBlocksAreHighlighted() {
        let html = ArticleRenderer.body("""
        ```
        let Root = "a"
        ```

        ```swift
        // "x" < y
        ```
        """)
        #expect(html.contains("<pre><code>let Root = &quot;a&quot;\n</code></pre>"))
        #expect(html.contains(#"<span class="tok-comment">// &quot;x&quot; &lt; y</span>"#))
    }

    @Test func headingsGetGitHubAnchors() {
        let html = ArticleRenderer.body("""
        # Binary Search
        ## The `insert()` function
        ## Big-O: O(log n)!
        ## Binary Search
        """)
        #expect(html.contains(#"<h1 id="binary-search">Binary Search</h1>"#))
        #expect(html.contains(#"<h2 id="the-insert-function">The <code>insert()</code> function</h2>"#))
        #expect(html.contains(#"<h2 id="big-o-olog-n">Big-O: O(log n)!</h2>"#))
        #expect(html.contains(#"<h2 id="binary-search-1">Binary Search</h2>"#))
    }

    @Test func imagesKeepAltTextAndLinksEscapeAttributes() {
        let html = ArticleRenderer.body(#"![A sorted array](Images/a%20b.png 'Say "hi"') and [link](topic://heap#sift?a=1&b=2)"#)
        #expect(html.contains(#"<img src="Images/a%20b.png" alt="A sorted array" title="Say &quot;hi&quot;" loading="lazy">"#))
        #expect(html.contains(#"<a href="topic://heap#sift?a=1&amp;b=2">link</a>"#))
    }

    @Test func rawHTMLPassesThrough() {
        let html = ArticleRenderer.body(#"<img src="Images/x.png" width="200"/> and H<sub>2</sub>O"#)
        #expect(html.contains(#"<img src="Images/x.png" width="200"/>"#))
        #expect(html.contains("H<sub>2</sub>O"))
    }

    @Test func tablesScrollAndKeepAlignment() {
        let html = ArticleRenderer.body("""
        | Name | Time |
        |:-----|-----:|
        | Heap | O(log n) |
        """)
        #expect(html.contains(#"<div class="table"><table>"#))
        #expect(html.contains(#"<th style="text-align: left">Name</th>"#))
        #expect(html.contains(#"<td style="text-align: right">O(log n)</td>"#))
    }

    @Test func documentLinksTheReaderStylesheet() {
        let page = ArticleRenderer.document(title: "Heap & Friends", markdown: "Hello")
        #expect(page.hasPrefix("<!DOCTYPE html>"))
        #expect(page.contains("<title>Heap &amp; Friends</title>"))
        #expect(page.contains(#"<link rel="stylesheet" href="/_reader/article.css">"#))
        #expect(page.contains("<p>Hello</p>"))
        #expect(page.contains(#"<meta http-equiv="Content-Security-Policy" content="default-src 'none'; img-src ads-content:; style-src ads-content: 'unsafe-inline'">"#))
    }
}
