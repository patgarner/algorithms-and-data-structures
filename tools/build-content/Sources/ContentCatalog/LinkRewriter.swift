import Foundation
import Markdown

/// Rewrites link and image destinations in markdown by editing the source text in place.
///
/// Only destinations change: the rest of the article stays byte-for-byte as written, so the renderer
/// sees what upstream wrote. Links are found through the markdown AST, so link-like text in code
/// (`[UInt8](self.utf8)`) is left alone. `src`/`href` attributes in raw HTML (`<img src="…">`) are rewritten too.
public enum LinkRewriter {
    public enum Kind: Sendable {
        case link, image
    }

    /// `resolve` gets each raw destination as written and returns its replacement, or nil to keep it.
    public static func rewrite(_ markdown: String, resolve: (_ destination: String, _ kind: Kind) -> String?) -> String {
        let bytes = Array(markdown.utf8)
        let lineStarts = [0] + bytes.indices.filter { bytes[$0] == UInt8(ascii: "\n") }.map { $0 + 1 }

        func offset(_ location: SourceLocation) -> Int? {
            guard location.line >= 1, location.line <= lineStarts.count else { return nil }
            let value = lineStarts[location.line - 1] + location.column - 1
            return value <= bytes.count ? value : nil
        }

        var collector = Collector()
        collector.visit(Document(parsing: markdown, options: [.disableSmartOpts]))

        var edits: [(range: Range<Int>, text: String)] = []
        for node in collector.nodes {
            guard let range = node.range, let start = offset(range.lowerBound), let end = offset(range.upperBound), start < end else { continue }
            switch node.kind {
            case .inline(let kind):
                guard let destination = inlineDestination(in: bytes, start..<end) else { continue }
                let raw = String(decoding: bytes[destination], as: UTF8.self)
                if let replacement = resolve(raw, kind) {
                    edits.append((destination, angleBracketsIfNeeded(replacement, original: bytes, destination)))
                }
            case .html:
                for (attribute, kind) in htmlAttributes(in: bytes, start..<end) {
                    let raw = String(decoding: bytes[attribute], as: UTF8.self)
                    if let replacement = resolve(raw, kind) {
                        edits.append((attribute, replacement))
                    }
                }
            }
        }

        var output = bytes
        for edit in edits.sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
            output.replaceSubrange(edit.range, with: Array(edit.text.utf8))
        }
        return String(decoding: output, as: UTF8.self)
    }

    private struct Node {
        enum Kind {
            case inline(LinkRewriter.Kind)
            case html
        }

        var kind: Kind
        var range: SourceRange?
    }

    private struct Collector: MarkupWalker {
        var nodes: [Node] = []

        mutating func visitLink(_ link: Link) {
            nodes.append(Node(kind: .inline(.link), range: link.range))
            descendInto(link)
        }

        mutating func visitImage(_ image: Image) {
            nodes.append(Node(kind: .inline(.image), range: image.range))
            descendInto(image)
        }

        mutating func visitInlineHTML(_ html: InlineHTML) {
            nodes.append(Node(kind: .html, range: html.range))
        }

        mutating func visitHTMLBlock(_ html: HTMLBlock) {
            nodes.append(Node(kind: .html, range: html.range))
        }
    }

    /// The destination bytes of an inline link or image: after the last `](`, up to whitespace
    /// or the closing `)`. Returns nil for reference-style links and autolinks, which have none.
    static func inlineDestination(in bytes: [UInt8], _ range: Range<Int>) -> Range<Int>? {
        let close = UInt8(ascii: "]"), open = UInt8(ascii: "(")
        var marker: Int?
        var i = range.upperBound - 2
        while i >= range.lowerBound {
            if bytes[i] == close, bytes[i + 1] == open { marker = i + 2; break }
            i -= 1
        }
        guard var cursor = marker else { return nil }
        while cursor < range.upperBound, bytes[cursor] == UInt8(ascii: " ") || bytes[cursor] == UInt8(ascii: "\t") { cursor += 1 }
        guard cursor < range.upperBound else { return nil }

        if bytes[cursor] == UInt8(ascii: "<") {
            let start = cursor + 1
            var end = start
            while end < range.upperBound, bytes[end] != UInt8(ascii: ">") { end += 1 }
            return end < range.upperBound ? start..<end : nil
        }

        let start = cursor
        var depth = 0
        var end = start
        while end < range.upperBound {
            let byte = bytes[end]
            if byte == UInt8(ascii: "\\"), end + 1 < range.upperBound { end += 2; continue }
            if byte == UInt8(ascii: " ") || byte == UInt8(ascii: "\t") || byte == UInt8(ascii: "\n") { break }
            if byte == open { depth += 1 }
            if byte == UInt8(ascii: ")") {
                if depth == 0 { break }
                depth -= 1
            }
            end += 1
        }
        return start < end ? start..<end : nil
    }

    /// `src="…"` (image) and `href="…"` (link) attribute values in raw HTML.
    static func htmlAttributes(in bytes: [UInt8], _ range: Range<Int>) -> [(Range<Int>, Kind)] {
        let text = String(decoding: bytes[range], as: UTF8.self)
        guard let regex = try? Regex(#"(?i)\b(src|href)\s*=\s*(["'])(.*?)\2"#) else { return [] }
        var result: [(Range<Int>, Kind)] = []
        for match in text.matches(of: regex) {
            guard let name = match.output[1].substring, let value = match.output[3].range else { continue }
            let lower = range.lowerBound + text.utf8.distance(from: text.startIndex, to: value.lowerBound)
            let upper = range.lowerBound + text.utf8.distance(from: text.startIndex, to: value.upperBound)
            result.append((lower..<upper, name.lowercased() == "src" ? .image : .link))
        }
        return result
    }

    /// A bare destination can't contain spaces, so wrap it in `<…>` if the replacement has any
    /// and the original wasn't already wrapped.
    private static func angleBracketsIfNeeded(_ replacement: String, original bytes: [UInt8], _ range: Range<Int>) -> String {
        let wrapped = range.lowerBound > 0 && bytes[range.lowerBound - 1] == UInt8(ascii: "<")
        return !wrapped && replacement.contains(" ") ? "<\(replacement)>" : replacement
    }
}
