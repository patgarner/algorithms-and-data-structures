import ContentKit
import Foundation
import Markdown

/// Renders an article's markdown to the HTML page the app's web view shows (docs/SPEC.md §5, Rendering).
///
/// Rendering happens here, at build time, so the app ships no markdown parser and no third-party
/// JavaScript: the web view loads plain HTML plus the app's stylesheet. swift-markdown's own
/// `HTMLFormatter` isn't used because it doesn't escape text or code (`Array<Int>` would become a tag),
/// drops image alt text, and gives headings no ids for `topic://<id>#fragment` links to land on.
public enum ArticleRenderer {
    /// A complete HTML document for `markdown`, styled by the app's `/_reader/article.css`.
    public static func document(title: String, markdown: String) -> String {
        """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <meta name="color-scheme" content="light dark">
        <meta http-equiv="Content-Security-Policy" content="\(contentSecurityPolicy)">
        <title>\(escape(title))</title>
        <link rel="stylesheet" href="/\(ContentURL.readerDirectory)/article.css">
        </head>
        <body>
        <article>
        \(body(markdown))</article>
        </body>
        </html>

        """
    }

    /// Pages load nothing from outside the bundle and run no script. A few upstream articles still point
    /// at web images (build-content warns about each), and this keeps them from reaching the network:
    /// their alt text shows instead. Inline styles are allowed for table alignment.
    static let contentSecurityPolicy =
        "default-src 'none'; img-src \(ContentURL.scheme):; style-src \(ContentURL.scheme): 'unsafe-inline'"

    /// The article's HTML, without the surrounding document.
    public static func body(_ markdown: String) -> String {
        var walker = Walker()
        walker.visit(Document(parsing: markdown))
        return walker.html
    }

    /// GitHub's anchor for a heading: lowercase, punctuation dropped, spaces to hyphens.
    /// Repeats get `-1`, `-2`, … in `used`, as on GitHub, so upstream's `#fragment` links still work.
    static func anchor(_ text: String, used: inout [String: Int]) -> String {
        var slug = ""
        for character in text.lowercased() {
            if character == " " {
                slug.append("-")
            } else if character == "-" || character == "_" || character.isLetter || character.isNumber {
                slug.append(character)
            }
        }
        let count = used[slug, default: 0]
        used[slug] = count + 1
        return count == 0 ? slug : "\(slug)-\(count)"
    }

    /// Swift source as HTML, each highlighted token in a `<span class="tok-…">`, the same lexer the
    /// app's Code view uses. `article.css` colours the classes.
    static func highlightedSwift(_ code: String) -> String {
        var html = ""
        for token in SwiftHighlighter.tokens(code) {
            let text = escape(String(token.text))
            html += token.kind == .plain ? text : "<span class=\"tok-\(token.kind.rawValue)\">\(text)</span>"
        }
        return html
    }

    static func escape(_ text: String) -> String {
        var result = ""
        result.reserveCapacity(text.utf8.count)
        for character in text {
            switch character {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += "&quot;"
            default: result.append(character)
            }
        }
        return result
    }

    private struct Walker: MarkupWalker {
        var html = ""
        var anchors: [String: Int] = [:]
        var alignments: [Table.ColumnAlignment?] = []
        var column = 0
        var inTableHead = false

        // MARK: Blocks

        mutating func visitParagraph(_ paragraph: Paragraph) {
            html += "<p>"
            descendInto(paragraph)
            html += "</p>\n"
        }

        mutating func visitHeading(_ heading: Heading) {
            let id = ArticleRenderer.anchor(heading.plainText, used: &anchors)
            html += "<h\(heading.level) id=\"\(ArticleRenderer.escape(id))\">"
            descendInto(heading)
            html += "</h\(heading.level)>\n"
        }

        mutating func visitBlockQuote(_ blockQuote: BlockQuote) {
            html += "<blockquote>\n"
            descendInto(blockQuote)
            html += "</blockquote>\n"
        }

        mutating func visitCodeBlock(_ codeBlock: CodeBlock) {
            // Upstream spells Swift a few ways ("Swift", "swifr"); the class is only a styling hook.
            let language = codeBlock.language?.lowercased().filter { $0.isLetter || $0.isNumber || $0 == "-" } ?? ""
            let attribute = language.isEmpty ? "" : " class=\"language-\(language)\""
            // Only blocks marked Swift: unmarked ones are mostly ASCII diagrams and array traces.
            let code = language == "swift" ? ArticleRenderer.highlightedSwift(codeBlock.code) : ArticleRenderer.escape(codeBlock.code)
            html += "<pre><code\(attribute)>\(code)</code></pre>\n"
        }

        mutating func visitThematicBreak(_ thematicBreak: ThematicBreak) {
            html += "<hr>\n"
        }

        mutating func visitHTMLBlock(_ block: HTMLBlock) {
            html += block.rawHTML
        }

        mutating func visitOrderedList(_ list: OrderedList) {
            html += list.startIndex == 1 ? "<ol>\n" : "<ol start=\"\(list.startIndex)\">\n"
            descendInto(list)
            html += "</ol>\n"
        }

        mutating func visitUnorderedList(_ list: UnorderedList) {
            html += "<ul>\n"
            descendInto(list)
            html += "</ul>\n"
        }

        mutating func visitListItem(_ item: ListItem) {
            html += "<li>"
            if let checkbox = item.checkbox {
                html += checkbox == .checked ? "<input type=\"checkbox\" disabled checked> " : "<input type=\"checkbox\" disabled> "
            }
            descendInto(item)
            html += "</li>\n"
        }

        /// Wrapped so a wide table scrolls sideways instead of widening the page.
        mutating func visitTable(_ table: Table) {
            alignments = table.columnAlignments
            html += "<div class=\"table\"><table>\n"
            descendInto(table)
            html += "</table></div>\n"
            alignments = []
        }

        mutating func visitTableHead(_ head: Table.Head) {
            html += "<thead>\n<tr>\n"
            inTableHead = true
            column = 0
            descendInto(head)
            inTableHead = false
            html += "</tr>\n</thead>\n"
        }

        mutating func visitTableBody(_ body: Table.Body) {
            guard !body.isEmpty else { return }
            html += "<tbody>\n"
            descendInto(body)
            html += "</tbody>\n"
        }

        mutating func visitTableRow(_ row: Table.Row) {
            html += "<tr>\n"
            column = 0
            descendInto(row)
            html += "</tr>\n"
        }

        mutating func visitTableCell(_ cell: Table.Cell) {
            defer { column += 1 }
            guard cell.colspan > 0, cell.rowspan > 0 else { return }
            let tag = inTableHead ? "th" : "td"
            html += "<\(tag)"
            if column < alignments.count, let alignment = alignments[column] {
                html += " style=\"text-align: \(alignment)\""
            }
            if cell.rowspan > 1 { html += " rowspan=\"\(cell.rowspan)\"" }
            if cell.colspan > 1 { html += " colspan=\"\(cell.colspan)\"" }
            html += ">"
            descendInto(cell)
            html += "</\(tag)>\n"
        }

        // MARK: Inlines

        mutating func visitText(_ text: Markdown.Text) {
            html += ArticleRenderer.escape(text.string)
        }

        mutating func visitInlineCode(_ code: InlineCode) {
            html += "<code>\(ArticleRenderer.escape(code.code))</code>"
        }

        mutating func visitEmphasis(_ emphasis: Emphasis) {
            html += "<em>"
            descendInto(emphasis)
            html += "</em>"
        }

        mutating func visitStrong(_ strong: Strong) {
            html += "<strong>"
            descendInto(strong)
            html += "</strong>"
        }

        mutating func visitStrikethrough(_ strikethrough: Strikethrough) {
            html += "<del>"
            descendInto(strikethrough)
            html += "</del>"
        }

        mutating func visitLink(_ link: Link) {
            html += "<a"
            if let destination = link.destination { html += " href=\"\(ArticleRenderer.escape(destination))\"" }
            if let title = link.title, !title.isEmpty { html += " title=\"\(ArticleRenderer.escape(title))\"" }
            html += ">"
            descendInto(link)
            html += "</a>"
        }

        mutating func visitImage(_ image: Image) {
            html += "<img"
            if let source = image.source { html += " src=\"\(ArticleRenderer.escape(source))\"" }
            html += " alt=\"\(ArticleRenderer.escape(image.plainText))\""
            if let title = image.title, !title.isEmpty { html += " title=\"\(ArticleRenderer.escape(title))\"" }
            html += " loading=\"lazy\">"
        }

        mutating func visitInlineHTML(_ inline: InlineHTML) {
            html += inline.rawHTML
        }

        mutating func visitSoftBreak(_ softBreak: SoftBreak) {
            html += "\n"
        }

        mutating func visitLineBreak(_ lineBreak: LineBreak) {
            html += "<br>\n"
        }

        mutating func visitSymbolLink(_ symbolLink: SymbolLink) {
            html += "<code>\(ArticleRenderer.escape(symbolLink.destination ?? ""))</code>"
        }
    }
}
