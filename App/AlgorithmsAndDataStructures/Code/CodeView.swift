import ContentKit
import SwiftUI

/// A topic's Swift sources: pick a file, read it highlighted, copy or share it.
///
/// Native text rather than a web view, so selection, Dynamic Type and the share sheet are the
/// system's own. The source is one `Text`: SwiftUI can't select across several `Text` views (there's
/// no `NSTextView`/`UITextView`-style range across views), so per-line views would make copying a
/// few lines impossible. Lines don't wrap; the view scrolls sideways instead, like an editor.
struct CodeView: View {
    let library: ContentLibrary
    let topicID: Topic.ID
    /// Bundle path of the file to show. Nil shows the first.
    @Binding var selection: String?

    var body: some View {
        let files = library.files(for: topicID)?.code ?? []
        let file = selection.flatMap { files.contains($0) ? $0 : nil } ?? files.first
        Group {
            if let file {
                SourceFileView(url: library.bundleURL.appending(path: file))
                    .id(file)
                    .toolbar {
                        ToolbarItemGroup(placement: .codeActions) {
                            if files.count > 1 {
                                Picker("File", selection: Binding(get: { file }, set: { selection = $0 })) {
                                    ForEach(files, id: \.self) { path in
                                        Text(displayName(path)).tag(path)
                                    }
                                }
                                .pickerStyle(.menu)
                            }
                        }
                    }
            } else {
                ContentUnavailableView("No Swift Sources", systemImage: "swift", description: Text("This topic has no implementation."))
            }
        }
    }

    /// The path inside the topic folder: `Stack.swift`, `Stack.playground/Contents.swift`.
    private func displayName(_ path: String) -> String {
        let prefix = "\(topicID)/"
        return path.hasPrefix(prefix) ? String(path.dropFirst(prefix.count)) : path
    }
}

/// One source file, highlighted, with line numbers, Copy and Share.
private struct SourceFileView: View {
    let url: URL

    @State private var source: Result<HighlightedSource, any Error>?

    var body: some View {
        Group {
            switch source {
            case nil:
                ProgressView()
            case .failure(let error):
                ContentUnavailableView("Couldn't Open the File", systemImage: "exclamationmark.triangle", description: Text(error.localizedDescription))
            case .success(let source):
                ScrollView([.horizontal, .vertical]) {
                    // Lazy, in chunks: one `Text` for a whole 800-line file took seconds to lay out,
                    // and selectable text is laid out in full. A chunk keeps selection useful (a
                    // function or two at a time) while only what's on screen is laid out.
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(source.chunks) { chunk in
                            HStack(alignment: .top, spacing: 16) {
                                Text(chunk.lineNumbers)
                                    .foregroundStyle(.tertiary)
                                    .accessibilityHidden(true)
                                Text(chunk.text)
                                    .textSelection(.enabled)
                            }
                            .fixedSize()
                        }
                    }
                    .font(.system(.callout, design: .monospaced))
                    .padding()
                }
                // A two-axis scroll view centres content smaller than itself; code reads from the top left.
                .defaultScrollAnchor(.topLeading, for: .alignment)
                .toolbar {
                    ToolbarItemGroup(placement: .codeActions) {
                        Spacer()
                        Button("Copy", systemImage: "doc.on.doc") {
                            Pasteboard.copy(source.plain)
                        }
                        ShareLink(item: url, preview: SharePreview(url.lastPathComponent))
                    }
                }
            }
        }
        .task(id: url) {
            do {
                source = .success(try await HighlightedSource.load(url))
            } catch {
                source = .failure(error)
            }
        }
    }
}

/// A file's text with highlighting applied, in chunks of lines ready for `Text`.
nonisolated private struct HighlightedSource: Sendable {
    struct Chunk: Identifiable, Sendable {
        let id: Int
        let text: AttributedString
        /// Right-aligned with spaces, so the column lines up in a monospaced font.
        let lineNumbers: String
    }

    static let linesPerChunk = 40

    let plain: String
    let chunks: [Chunk]

    /// Reads and highlights off the main actor. The largest file (820 lines) takes about 0.1 s
    /// in a debug build on the simulator.
    @concurrent
    static func load(_ url: URL) async throws -> HighlightedSource {
        let plain = try String(contentsOf: url, encoding: .utf8)

        var lines: [AttributedString] = [AttributedString()]
        for token in SwiftHighlighter.tokens(plain) {
            for (index, piece) in token.text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                if index > 0 { lines.append(AttributedString()) }
                guard !piece.isEmpty else { continue }
                var run = AttributedString(piece)
                if let color = token.kind.color {
                    run.foregroundColor = color
                }
                if token.kind == .keyword {
                    run.inlinePresentationIntent = .stronglyEmphasized
                }
                lines[lines.count - 1].append(run)
            }
        }
        // A trailing newline doesn't start another line.
        if plain.hasSuffix("\n"), lines.count > 1 { lines.removeLast() }

        let width = String(lines.count).count
        var chunks: [Chunk] = []
        for start in stride(from: 0, to: lines.count, by: linesPerChunk) {
            let range = start..<min(start + linesPerChunk, lines.count)
            var text = AttributedString()
            for (offset, line) in lines[range].enumerated() {
                if offset > 0 { text.append(AttributedString("\n")) }
                text.append(line)
            }
            let numbers = range.map { number in
                let label = String(number + 1)
                return String(repeating: " ", count: width - label.count) + label
            }
            chunks.append(Chunk(id: start, text: text, lineNumbers: numbers.joined(separator: "\n")))
        }
        return HighlightedSource(plain: plain, chunks: chunks)
    }
}

extension ToolbarItemPlacement {
    /// Copy, Share and the file menu: the bottom bar on iPhone and iPad, where the navigation bar
    /// already holds the Article/Code switch; the window toolbar on the Mac.
    static var codeActions: ToolbarItemPlacement {
        #if os(iOS)
        .bottomBar
        #else
        .automatic
        #endif
    }
}

extension SwiftHighlighter.Kind {
    /// Close to Xcode's default theme. System colours, so they adapt to light and dark by themselves.
    nonisolated var color: Color? {
        switch self {
        case .plain: nil
        case .keyword: .pink
        case .type: .purple
        case .string: .red
        case .number: .blue
        case .comment: .gray
        case .attribute, .directive: .orange
        }
    }
}

/// `UIPasteboard` on iOS, `NSPasteboard` on the Mac. SwiftUI has no copy action of its own outside text selection.
enum Pasteboard {
    static func copy(_ string: String) {
        #if os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
        #else
        UIPasteboard.general.string = string
        #endif
    }
}
