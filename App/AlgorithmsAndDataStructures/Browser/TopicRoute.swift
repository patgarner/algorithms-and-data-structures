import ContentKit
import SwiftUI

/// A topic pushed onto a navigation stack: from Home, About's list of authors, or a link in another article.
struct TopicRoute: Hashable {
    let id: Topic.ID
    var fragment: String? = nil
    /// Set for a `code://` link: open the topic's Code view at this path.
    var codePath: String? = nil
}

extension TopicRoute {
    /// The route for a link that leaves the current topic: another article, or another topic's code.
    /// Nil for links that don't open a topic, and for topics the library doesn't have.
    init?(_ link: ArticleLink, in library: ContentLibrary) {
        switch link {
        case .topic(let id, let fragment) where library.topic(id: id) != nil:
            self.init(id: id, fragment: fragment)
        case .code(let topicID, let path) where library.topic(id: topicID) != nil:
            self.init(id: topicID, codePath: path)
        default:
            return nil
        }
    }
}

/// The destination for a `TopicRoute`, for any stack that pushes them. `openLink` receives links
/// that leave the topic; push `TopicRoute(link, in:)` onto the same stack so Back returns here.
struct TopicRouteDestination: View {
    let library: ContentLibrary
    let route: TopicRoute
    let openLink: (ArticleLink) -> Void

    var body: some View {
        if let topic = library.topic(id: route.id) {
            TopicDetailView(library: library, topic: topic, fragment: route.fragment, codePath: route.codePath, openLink: openLink)
        } else {
            ContentUnavailableView("Topic Not Found", systemImage: "doc.questionmark")
        }
    }
}
