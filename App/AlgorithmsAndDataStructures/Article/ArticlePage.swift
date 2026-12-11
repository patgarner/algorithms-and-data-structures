import ContentKit
import Foundation
import Observation
import SwiftUI
import WebKit

/// One article web page and its load state.
///
/// SwiftUI's `WebPage` is the model half of what was `WKWebView`: it loads, navigates and reports
/// progress, and `WebView(page)` only draws it. So the page outlives view updates here, in an
/// `@Observable` held in `@State`, and is reused when the detail column switches topics.
@Observable
final class ArticlePage {
    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    private(set) var phase = Phase.loading
    let page: WebPage
    /// The Dynamic Type size the page's web content process started with.
    let dynamicTypeSize: DynamicTypeSize

    /// Called for `topic://` and `code://` links. Web links are passed to `openExternal`.
    @ObservationIgnored var openLink: (ArticleLink) -> Void = { _ in }
    @ObservationIgnored var openExternal: (URL) -> Void = { _ in }

    init(bundleURL: URL, dynamicTypeSize: DynamicTypeSize) {
        self.dynamicTypeSize = dynamicTypeSize
        var configuration = WebPage.Configuration()
        if let scheme = URLScheme(ContentURL.scheme) {
            configuration.urlSchemeHandlers[scheme] = ContentSchemeHandler(
                bundleURL: bundleURL,
                readerURL: Bundle.main.resourceURL ?? Bundle.main.bundleURL
            )
        }
        let decider = NavigationDecider()
        page = WebPage(configuration: configuration, navigationDecider: decider)
        decider.owner = self
    }

    func load(_ url: URL) async {
        phase = .loading
        do {
            // `.finished` means the page has drawn: show it then, whenever the sequence itself ends.
            for try await event in page.load(url) where event == .finished {
                break
            }
            guard !Task.isCancelled else { return }
            phase = .loaded
        } catch {
            guard !Task.isCancelled else { return }
            phase = .failed(Self.describe(error))
        }
    }

    func fail(_ message: String) {
        phase = .failed(message)
    }

    private static func describe(_ error: any Error) -> String {
        switch error {
        case WebPage.NavigationError.failedProvisionalNavigation(let underlying):
            underlying.localizedDescription
        case WebPage.NavigationError.webContentProcessTerminated:
            "The page stopped unexpectedly."
        default:
            error.localizedDescription
        }
    }

    /// Lets the page move within the bundle (anchors, a full-size image) and hands every other link to the app.
    ///
    /// A class so it can point back at its page weakly: `WebPage` keeps its decider, and the page keeps the `WebPage`.
    private final class NavigationDecider: WebPage.NavigationDeciding {
        weak var owner: ArticlePage?

        func decidePolicy(for action: WebPage.NavigationAction, preferences: inout WebPage.NavigationPreferences) async -> WKNavigationActionPolicy {
            guard let url = action.request.url else { return .cancel }
            let link = ArticleLink(url)
            if case .content = link { return .allow }
            // Only a tap opens anything: a script or a subframe can't send the app elsewhere.
            guard action.navigationType == .linkActivated, action.target?.isMainFrame != false else { return .cancel }
            switch link {
            case .topic, .code: owner?.openLink(link)
            case .external(let url): owner?.openExternal(url)
            case .content, .unsupported: break
            }
            return .cancel
        }
    }
}
