import ContentKit
import SwiftUI

/// What the sidebar can select: Home, the two fixed sections, or a category by id.
enum SidebarItem: Hashable {
    case home
    case introduction
    case gettingStarted
    case category(String)
}

/// A topic pushed onto a navigation stack: from Home, or from a link in another article.
struct TopicRoute: Hashable {
    let id: Topic.ID
    var fragment: String? = nil
}

/// A `code://` link from an article: Swift files in a topic.
struct CodeRoute: Hashable {
    let topicID: Topic.ID
    let path: String
}

/// Sidebar → topic list → detail, with Home filling the content and detail area.
///
/// This is UIKit's triple-column `UISplitViewController` (AppKit's `NSSplitViewController` with a
/// sidebar item). In SwiftUI the columns are driven by selection bindings instead of `show(_:sender:)`,
/// and on compact width the split view collapses into a navigation stack by itself: the selections
/// become the push/pop state, so there's no separate iPhone code path.
///
/// A three-column split view can't hide just its middle column, so while Home is selected the
/// browser is a two-column split whose detail is a `NavigationStack` rooted at Home. Choosing
/// anything else switches back to three columns.
///
/// Links between articles push onto a stack in whichever column shows the article (Home's, or the
/// detail column's), so Back returns to the article that had the link.
struct BrowserView: View {
    let library: ContentLibrary

    @State private var sidebarSelection: SidebarItem? = .home
    @State private var topicSelection: Topic.ID?
    @State private var homePath = NavigationPath()
    @State private var detailPath = NavigationPath()
    /// On iPhone: which column shows first. Home at launch; a category's list after choosing one.
    @State private var compactColumn = NavigationSplitViewColumn.detail

    private var isHome: Bool { sidebarSelection == nil || sidebarSelection == .home }

    var body: some View {
        Group {
            if isHome {
                NavigationSplitView(preferredCompactColumn: $compactColumn) {
                    sidebar
                } detail: {
                    NavigationStack(path: $homePath) {
                        HomeView(outline: library.outline) { category in
                            sidebarSelection = .category(category)
                        }
                        .routeDestinations { route in
                            detail(for: route.id, fragment: route.fragment)
                        } code: { route in
                            SourceFilesView(library: library, topicID: route.topicID, path: route.path)
                        }
                    }
                }
            } else {
                NavigationSplitView(preferredCompactColumn: $compactColumn) {
                    sidebar
                } content: {
                    if let sidebarSelection {
                        TopicListView(
                            title: title(for: sidebarSelection),
                            subsections: subsections(for: sidebarSelection),
                            selection: $topicSelection
                        )
                    }
                } detail: {
                    NavigationStack(path: $detailPath) {
                        detail(for: topicSelection)
                            .routeDestinations { route in
                                detail(for: route.id, fragment: route.fragment)
                            } code: { route in
                                SourceFilesView(library: library, topicID: route.topicID, path: route.path)
                            }
                    }
                }
            }
        }
        .onChange(of: sidebarSelection) {
            topicSelection = nil
            homePath = NavigationPath()
            compactColumn = isHome ? .detail : .content
        }
        .onChange(of: topicSelection) {
            detailPath = NavigationPath()
        }
    }

    private var sidebar: some View {
        SidebarView(outline: library.outline, selection: $sidebarSelection)
    }

    @ViewBuilder
    private func detail(for id: Topic.ID?, fragment: String? = nil) -> some View {
        if let id, let topic = library.topic(id: id) {
            TopicDetailView(library: library, topic: topic, fragment: fragment, openLink: open)
        } else {
            ContentUnavailableView("Choose a Topic", systemImage: "doc.text")
        }
    }

    /// Pushes a `topic://` or `code://` link's destination onto the stack that's showing.
    private func open(_ link: ArticleLink) {
        switch link {
        case .topic(let id, let fragment) where library.topic(id: id) != nil:
            push(TopicRoute(id: id, fragment: fragment))
        case .code(let topicID, let path) where library.files(for: topicID) != nil:
            push(CodeRoute(topicID: topicID, path: path))
        default:
            break
        }
    }

    private func push(_ route: some Hashable) {
        if isHome {
            homePath.append(route)
        } else {
            detailPath.append(route)
        }
    }

    private func title(for item: SidebarItem) -> String {
        switch item {
        case .home: "Home"
        case .introduction: library.outline.introductionSection.title
        case .gettingStarted: library.outline.gettingStartedSection.title
        case .category(let id): category(id)?.title ?? ""
        }
    }

    private func subsections(for item: SidebarItem) -> [Subsection] {
        switch item {
        case .home: []
        case .introduction: [Subsection(topics: library.outline.introduction)]
        case .gettingStarted: [Subsection(topics: library.outline.gettingStarted)]
        case .category(let id): category(id)?.subsections ?? []
        }
    }

    private func category(_ id: String) -> ContentCategory? {
        library.outline.groups.lazy.flatMap(\.categories).first { $0.id == id }
    }
}

private extension View {
    func routeDestinations(
        @ViewBuilder topic: @escaping (TopicRoute) -> some View,
        @ViewBuilder code: @escaping (CodeRoute) -> some View
    ) -> some View {
        navigationDestination(for: TopicRoute.self, destination: topic)
            .navigationDestination(for: CodeRoute.self, destination: code)
    }
}
