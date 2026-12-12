import Foundation
import Testing
@testable import ContentKit

struct SwiftHighlighterTests {
    typealias Kind = SwiftHighlighter.Kind

    /// The non-plain tokens, as (kind, text) pairs.
    func marked(_ source: String) -> [(Kind, String)] {
        SwiftHighlighter.tokens(source).filter { $0.kind != .plain }.map { ($0.kind, String($0.text)) }
    }

    func expectMarked(_ source: String, _ expected: [(Kind, String)], sourceLocation: SourceLocation = #_sourceLocation) {
        let actual = marked(source)
        #expect(actual.map(\.0) == expected.map(\.0), sourceLocation: sourceLocation)
        #expect(actual.map(\.1) == expected.map(\.1), sourceLocation: sourceLocation)
    }

    @Test func keywordsTypesAndNumbers() {
        expectMarked("public func push(_ element: Int) -> Bool { return count > 0x1F }", [
            (.keyword, "public"), (.keyword, "func"), (.type, "Int"), (.type, "Bool"), (.keyword, "return"), (.number, "0x1F"),
        ])
        expectMarked("let x = 1_000.5e-3", [(.keyword, "let"), (.number, "1_000.5e-3")])
    }

    @Test func memberNamesAndBackticksAreNotKeywords() {
        expectMarked("x.default; Foo.init(); let `class` = 1", [(.type, "Foo"), (.keyword, "let"), (.number, "1")])
    }

    @Test func digitsInsideIdentifiersAreNotNumbers() {
        expectMarked("var a1b2 = log2(8)", [(.keyword, "var"), (.number, "8")])
    }

    @Test func comments() {
        expectMarked("a /* outer /* nested */ still comment */ b // line\nc", [
            (.comment, "/* outer /* nested */ still comment */"), (.comment, "// line"),
        ])
        expectMarked("/// Doc for `Stack`.\nstruct Stack {}", [(.comment, "/// Doc for `Stack`."), (.keyword, "struct"), (.type, "Stack")])
    }

    @Test func stringsWithEscapesAndInterpolation() {
        expectMarked(#"let s = "a \"q\" \(count + 1) b""#, [
            (.keyword, "let"), (.string, #""a \"q\" \("#), (.number, "1"), (.string, #") b""#),
        ])
        expectMarked(#"print("\(Array<Int>(), "x")")"#, [
            // Adjacent runs of one kind merge: the inner "x" and the outer string's `)"`.
            (.string, #""\("#), (.type, "Array"), (.type, "Int"), (.string, #""x")""#),
        ])
    }

    @Test func rawAndMultilineStrings() {
        expectMarked(##"let r = #"no \(interp) "here""#"##, [(.keyword, "let"), (.string, ##"#"no \(interp) "here""#"##)])
        let multiline = "let m = \"\"\"\n  line \"one\"\n  \"\"\"\nreturn"
        expectMarked(multiline, [(.keyword, "let"), (.string, "\"\"\"\n  line \"one\"\n  \"\"\""), (.keyword, "return")])
    }

    @Test func unterminatedStringStopsAtEndOfLine() {
        expectMarked("let s = \"oops\nlet t = 1", [(.keyword, "let"), (.string, "\"oops"), (.keyword, "let"), (.number, "1")])
    }

    @Test func attributesAndDirectives() {
        expectMarked("@discardableResult\n#if DEBUG\n#selector(f)\n#endif", [
            (.attribute, "@discardableResult"), (.directive, "#if"), (.type, "DEBUG"), (.directive, "#selector"), (.directive, "#endif"),
        ])
    }

    @Test(arguments: [
        "",
        "\"",
        "/*",
        "\"\\(",
        "#",
        "@",
        "let 🍕 = \"🍕\" // 🍕\n",
        "s = \"\"\"\n\\(a(\"b\"))\n\"\"\"",
        "x.0.1 + 0b1010 - 0o17",
    ])
    func tokensCoverTheSourceExactly(source: String) {
        #expect(SwiftHighlighter.tokens(source).map(\.text).joined() == source)
    }

    /// Set `CONTENT_BUNDLE` to a built Content.bundle to check every Swift file in it.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["CONTENT_BUNDLE"] != nil))
    func tokensCoverEveryBundledSource() throws {
        let bundle = URL(filePath: try #require(ProcessInfo.processInfo.environment["CONTENT_BUNDLE"]))
        let files = FileManager.default.enumerator(at: bundle, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        #expect(files.count > 100)
        for file in files {
            let source = try String(contentsOf: file, encoding: .utf8)
            #expect(SwiftHighlighter.tokens(source).map(\.text).joined() == source, "\(file.lastPathComponent)")
        }
    }
}
