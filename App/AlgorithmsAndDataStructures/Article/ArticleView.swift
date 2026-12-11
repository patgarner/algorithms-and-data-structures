import ContentKit
import SwiftUI
import WebKit

/// A topic's article, rendered from `Content.bundle` in a `WebView`.
///
/// Light/dark and Dynamic Type come from the stylesheet (`article.css`): `color-scheme` follows the
/// app's appearance, and on iOS the body font is `-apple-system-body`, which is the Dynamic Type size.
/// A web content process reads that size when it launches and doesn't follow later changes, so a
/// change of size replaces the page (and its process) rather than leaving the article at the old size.
struct ArticleView: View {
    let library: ContentLibrary
    let topic: Topic
    var fragment: String?
    /// Opens a `topic://` or `code://` link in the app.
    let openLink: (ArticleLink) -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var article: ArticlePage?

    var body: some View {
        ZStack {
            if let article {
                WebView(article.page)
                    .webViewContentBackground(.hidden)
                    .webViewBackForwardNavigationGestures(.enabled)
                    .webViewLinkPreviews(.disabled)
                    // Hidden until it has drawn, so a switch of topic doesn't flash the old one.
                    .opacity(article.phase == .loaded ? 1 : 0)
                status(of: article)
            }
        }
        .task(id: LoadKey(topic: topic.id, fragment: fragment, dynamicTypeSize: dynamicTypeSize)) {
            let article: ArticlePage
            if let existing = self.article, existing.dynamicTypeSize == dynamicTypeSize {
                article = existing
            } else {
                article = ArticlePage(bundleURL: library.bundleURL, dynamicTypeSize: dynamicTypeSize)
                self.article = article
            }
            article.openLink = openLink
            article.openExternal = { openURL($0) }
            await load(article)
        }
    }

    @ViewBuilder
    private func status(of article: ArticlePage) -> some View {
        switch article.phase {
        case .loading:
            // Only shows if a load is slow, and goes as soon as the page has drawn.
            ProgressView()
                .controlSize(.large)
                .transition(.asymmetric(insertion: .opacity.animation(.default.delay(0.4)), removal: .identity))
        case .loaded:
            EmptyView()
        case .failed(let message):
            ContentUnavailableView {
                Label("Article Couldn't Load", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") {
                    Task { await load(article) }
                }
            }
        }
    }

    private func load(_ article: ArticlePage) async {
        guard let files = library.files(for: topic.id) else {
            article.fail("\(topic.title) has no article in this build.")
            return
        }
        await article.load(ContentURL.article(files, fragment: fragment))
    }

    private struct LoadKey: Equatable {
        let topic: Topic.ID
        let fragment: String?
        let dynamicTypeSize: DynamicTypeSize
    }
}
