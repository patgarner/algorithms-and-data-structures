import ContentKit
import SwiftUI

/// The detail column for a topic: its article, or its Swift sources, switched in the toolbar.
struct TopicDetailView: View {
    enum Mode: Hashable {
        case article, code
    }

    let library: ContentLibrary
    let topic: Topic
    var fragment: String?
    /// A `code://` path to open in the Code view instead of the article.
    var codePath: String?
    /// Opens links that leave this topic.
    let openLink: (ArticleLink) -> Void

    @State private var mode = Mode.article
    @State private var codeFile: String?

    private var codeFiles: [String] { library.files(for: topic.id)?.code ?? [] }

    var body: some View {
        ZStack {
            // Kept alive while Code shows, so switching back doesn't reload the article.
            ArticleView(library: library, topic: topic, fragment: fragment, openLink: open)
                .opacity(mode == .article ? 1 : 0)
                .allowsHitTesting(mode == .article)
                .accessibilityHidden(mode != .article)
            if mode == .code {
                CodeView(library: library, topicID: topic.id, selection: $codeFile)
            }
        }
        .navigationTitle(topic.title)
        #if os(iOS)
        // The article starts with its own large heading.
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            if !codeFiles.isEmpty {
                ToolbarItem(placement: .principal) {
                    Picker("Show", selection: $mode) {
                        Text("Article").tag(Mode.article)
                        Text("Code").tag(Mode.code)
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }
        }
        .onAppear { showCode(at: codePath) }
        .onChange(of: topic.id) {
            mode = .article
            codeFile = nil
            showCode(at: codePath)
        }
    }

    private func open(_ link: ArticleLink) {
        if case .code(let id, let path) = link, id == topic.id {
            showCode(at: path)
        } else {
            openLink(link)
        }
    }

    /// Switches to Code, showing the first file at `path`: the file itself, or the first in a folder.
    private func showCode(at path: String?) {
        guard let path, !codeFiles.isEmpty else { return }
        let target = "\(topic.id)/\(path)"
        codeFile = codeFiles.first { path.isEmpty || $0 == target || $0.hasPrefix(target + "/") } ?? codeFiles.first
        mode = .code
    }
}
