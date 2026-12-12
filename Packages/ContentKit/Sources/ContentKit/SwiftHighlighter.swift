import Foundation

/// Splits Swift source into highlighting tokens.
///
/// A lexer, not a parser: it knows Swift's lexical structure (comments that nest, string literals
/// with interpolation, raw and multi-line strings, numbers, attributes, `#` directives, keywords) and
/// nothing about declarations. That's what colouring needs, and it stays small, dependency-free and
/// fast enough to run on every view. Text it doesn't recognise is `.plain`, so nothing is ever lost:
/// the tokens always cover the whole source, in order.
///
/// Used twice: by the app's Code view, and by build-content for the code blocks in articles.
public enum SwiftHighlighter {
    public enum Kind: String, Sendable, CaseIterable {
        case plain
        case keyword
        /// An identifier starting with an uppercase letter, which in Swift is almost always a type.
        case type
        case string
        case number
        case comment
        /// `@attribute`
        case attribute
        /// `#if`, `#selector` and other `#` keywords.
        case directive
    }

    public struct Token: Equatable, Sendable {
        public var kind: Kind
        public var text: Substring

        public init(kind: Kind, text: Substring) {
            self.kind = kind
            self.text = text
        }
    }

    public static func tokens(_ source: String) -> [Token] {
        var lexer = Lexer(source)
        lexer.run()
        return lexer.tokens
    }

    static let keywords: Set<Substring> = [
        // Declarations
        "associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func", "import", "init",
        "inout", "internal", "let", "open", "operator", "private", "precedencegroup", "protocol", "public",
        "rethrows", "static", "struct", "subscript", "typealias", "var", "actor", "macro", "nonisolated",
        "isolated", "consuming", "borrowing", "package",
        // Statements
        "break", "case", "catch", "continue", "default", "defer", "do", "else", "fallthrough", "for",
        "guard", "if", "in", "repeat", "return", "throw", "switch", "where", "while",
        // Expressions and types
        "Any", "as", "await", "false", "is", "nil", "self", "Self", "super", "throws", "true", "try",
        "async", "some", "any", "each",
        // Contextual keywords that read as keywords in practice
        "convenience", "dynamic", "final", "get", "indirect", "lazy", "mutating", "none", "nonmutating",
        "optional", "override", "required", "set", "unowned", "weak", "willSet", "didSet",
    ]

    private struct Lexer {
        let source: String
        let scalars: String.UnicodeScalarView
        var index: String.UnicodeScalarView.Index
        var tokens: [Token] = []
        /// Start of the run of plain text not yet emitted.
        var plainStart: String.UnicodeScalarView.Index

        init(_ source: String) {
            self.source = source
            scalars = source.unicodeScalars
            index = scalars.startIndex
            plainStart = index
        }

        var atEnd: Bool { index == scalars.endIndex }

        func peek(_ offset: Int = 0) -> Unicode.Scalar? {
            var i = index
            for _ in 0..<offset {
                guard i != scalars.endIndex else { return nil }
                i = scalars.index(after: i)
            }
            return i == scalars.endIndex ? nil : scalars[i]
        }

        mutating func advance(_ count: Int = 1) {
            for _ in 0..<count where index != scalars.endIndex {
                index = scalars.index(after: index)
            }
        }

        func starts(with text: String) -> Bool {
            source.unicodeScalars[index...].starts(with: text.unicodeScalars)
        }

        mutating func flushPlain(upTo end: String.UnicodeScalarView.Index) {
            if plainStart < end {
                append(.plain, plainStart..<end)
            }
        }

        mutating func append(_ kind: Kind, _ range: Range<String.UnicodeScalarView.Index>) {
            let text = source[range]
            if let last = tokens.last, last.kind == kind, last.text.endIndex == text.startIndex {
                tokens[tokens.count - 1].text = source[last.text.startIndex..<text.endIndex]
            } else {
                tokens.append(Token(kind: kind, text: text))
            }
        }

        /// Emits pending plain text, then `kind` from `start` to the current index.
        mutating func emit(_ kind: Kind, from start: String.UnicodeScalarView.Index) {
            flushPlain(upTo: start)
            append(kind, start..<index)
            plainStart = index
        }

        mutating func run() {
            while !atEnd {
                let start = index
                let c = scalars[index]
                if c == "/" && peek(1) == "/" {
                    while let next = peek(), next != "\n" { _ = next; advance() }
                    emit(.comment, from: start)
                } else if c == "/" && peek(1) == "*" {
                    blockComment()
                    emit(.comment, from: start)
                } else if c == "\"" || (c == "#" && rawStringAhead()) {
                    string(from: start)
                } else if c == "@" && isIdentifierStart(peek(1)) {
                    advance()
                    identifier()
                    emit(.attribute, from: start)
                } else if c == "#" && isIdentifierStart(peek(1)) {
                    advance()
                    identifier()
                    emit(.directive, from: start)
                } else if isDigit(c) && !previousIsIdentifierPart(start) {
                    number()
                    emit(.number, from: start)
                } else if c == "`" {
                    // A backticked identifier is never a keyword.
                    advance()
                    while let next = peek(), next != "`", next != "\n" { _ = next; advance() }
                    if peek() == "`" { advance() }
                } else if isIdentifierStart(c) {
                    identifier()
                    let word = source[start..<index]
                    if afterDot(start) {
                        // `.init`, `.self`, `x.default`: member names, not keywords.
                    } else if keywords.contains(word) {
                        emit(.keyword, from: start)
                    } else if let first = word.unicodeScalars.first, first.properties.isUppercase {
                        emit(.type, from: start)
                    }
                } else {
                    advance()
                }
            }
            flushPlain(upTo: index)
        }

        mutating func blockComment() {
            var depth = 0
            while !atEnd {
                if starts(with: "/*") {
                    depth += 1
                    advance(2)
                } else if starts(with: "*/") {
                    depth -= 1
                    advance(2)
                    if depth == 0 { return }
                } else {
                    advance()
                }
            }
        }

        func rawStringAhead() -> Bool {
            var offset = 0
            while peek(offset) == "#" { offset += 1 }
            return peek(offset) == "\""
        }

        /// A string literal, emitted as `.string` with any `\( … )` interpolations lexed as code.
        mutating func string(from start: String.UnicodeScalarView.Index) {
            var hashes = 0
            while peek() == "#" { hashes += 1; advance() }
            let multiline = starts(with: "\"\"\"")
            advance(multiline ? 3 : 1)
            let closing = (multiline ? "\"\"\"" : "\"") + String(repeating: "#", count: hashes)
            let interpolation = "\\" + String(repeating: "#", count: hashes) + "("
            var segmentStart = start

            while !atEnd {
                if starts(with: closing) {
                    advance(closing.unicodeScalars.count)
                    break
                }
                if !multiline && peek() == "\n" { break }
                if starts(with: interpolation) {
                    advance(interpolation.unicodeScalars.count)
                    emit(.string, from: segmentStart)
                    interpolatedExpression()
                    segmentStart = index
                    // The closing `)` belongs to the string's colour, like Xcode.
                    continue
                }
                if peek() == "\\" && hashes == 0 {
                    advance(2)
                    continue
                }
                advance()
            }
            emit(.string, from: segmentStart)
        }

        /// Lexes the code inside `\( … )` up to its matching `)`, which is left for the string.
        mutating func interpolatedExpression() {
            var depth = 1
            let outerTokensStart = index
            plainStart = outerTokensStart
            while !atEnd {
                let c = scalars[index]
                if c == "(" { depth += 1 }
                if c == ")" {
                    depth -= 1
                    if depth == 0 {
                        flushPlain(upTo: index)
                        plainStart = index
                        return
                    }
                }
                if c == "\"" {
                    string(from: index)
                    continue
                }
                let start = index
                if isIdentifierStart(c) {
                    identifier()
                    let word = source[start..<index]
                    if !afterDot(start) && keywords.contains(word) {
                        emit(.keyword, from: start)
                    } else if let first = word.unicodeScalars.first, first.properties.isUppercase, !afterDot(start) {
                        emit(.type, from: start)
                    }
                } else if isDigit(c) && !previousIsIdentifierPart(start) {
                    number()
                    emit(.number, from: start)
                } else {
                    advance()
                }
            }
            flushPlain(upTo: index)
            plainStart = index
        }

        mutating func identifier() {
            while let next = peek(), isIdentifierPart(next) { _ = next; advance() }
        }

        mutating func number() {
            if starts(with: "0x") || starts(with: "0X") || starts(with: "0b") || starts(with: "0o") {
                advance(2)
                while let next = peek(), next.properties.isASCIIHexDigit || next == "_" { _ = next; advance() }
                return
            }
            while let next = peek(), isDigit(next) || next == "_" { _ = next; advance() }
            if peek() == ".", let after = peek(1), isDigit(after) {
                advance()
                while let next = peek(), isDigit(next) || next == "_" { _ = next; advance() }
            }
            if peek() == "e" || peek() == "E" {
                var offset = 1
                if peek(1) == "-" || peek(1) == "+" { offset = 2 }
                if let digit = peek(offset), isDigit(digit) {
                    advance(offset)
                    while let next = peek(), isDigit(next) { _ = next; advance() }
                }
            }
        }

        func afterDot(_ start: String.UnicodeScalarView.Index) -> Bool {
            guard start > scalars.startIndex else { return false }
            return scalars[scalars.index(before: start)] == "."
        }

        func previousIsIdentifierPart(_ start: String.UnicodeScalarView.Index) -> Bool {
            guard start > scalars.startIndex else { return false }
            return isIdentifierPart(scalars[scalars.index(before: start)])
        }

        func isDigit(_ c: Unicode.Scalar) -> Bool {
            c >= "0" && c <= "9"
        }

        func isIdentifierStart(_ c: Unicode.Scalar?) -> Bool {
            guard let c else { return false }
            return c == "_" || c.properties.isAlphabetic
        }

        func isIdentifierPart(_ c: Unicode.Scalar) -> Bool {
            c == "_" || c.properties.isAlphabetic || isDigit(c) || c.properties.generalCategory == .decimalNumber
        }
    }
}
