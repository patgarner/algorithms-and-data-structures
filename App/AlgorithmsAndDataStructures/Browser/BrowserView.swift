import ContentKit
import SwiftUI

/// What the sidebar can select: Home, the two fixed sections, a category by id, or About.
enum SidebarItem: Hashable {
    case home
    case introduction
    case gettingStarted
    case category(String)
    /// iPhone and iPad only. On the Mac, About is a window opened from the app menu.
    case about

    /// Home and About fill the content and detail area instead of listing topics.
    var isPage: Bool {
        self == .home || self == .about
    }
}

/// A topic pushed onto a page's navigation stack (from Home, or About's list of authors).
struct TopicRoute: Hashable {
    let id: Topic.ID
}

/// Sidebar → topic list → detail, with Home and About filling the content and detail area.
///
/// This is UIKit's triple-column `UISplitViewController` (AppKit's `NSSplitViewController` with a
/// sidebar item). In SwiftUI the columns are driven by selection bindings instead of `show(_:sender:)`,
/// and on compact width the split view collapses into a navigation stack by itself: the selections
/// become the push/pop state, so there's no separate iPhone code path.
///
/// A three-column split view can't hide just its middle column, so while a page (Home or About) is
/// selected the browser is a two-column split whose detail is a `NavigationStack` rooted at that
/// page. Choosing anything else switches back to three columns.
struct BrowserView: View {
    let library: ContentLibrary

    @State private var sidebarSelection: SidebarItem? = .home
    @State private var topicSelection: Topic.ID?
    /// The page's stack: `TopicRoute`s, and About's `AboutRoute`s.
    @State private var pagePath = NavigationPath()
    /// On iPhone: which column shows first. Home at launch; a category's list after choosing one.
    @State private var compactColumn = NavigationSplitViewColumn.detail

    /// Nil selection (nothing chosen yet on iPhone) shows Home.
    private var page: SidebarItem? {
        guard let sidebarSelection else { return .home }
        return sidebarSelection.isPage ? sidebarSelection : nil
    }

    var body: some View {
        Group {
            if let page {
                NavigationSplitView(preferredCompactColumn: $compactColumn) {
                    sidebar
                } detail: {
                    NavigationStack(path: $pagePath) {
                        pageRoot(page)
                            .navigationDestination(for: TopicRoute.self) { route in
                                detail(for: route.id)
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
                    detail(for: topicSelection)
                }
            }
        }
        .onChange(of: sidebarSelection) {
            topicSelection = nil
            pagePath = NavigationPath()
            compactColumn = page != nil ? .detail : .content
        }
    }

    private var sidebar: some View {
        SidebarView(outline: library.outline, selection: $sidebarSelection)
    }

    @ViewBuilder
    private func pageRoot(_ page: SidebarItem) -> some View {
        if page == .about {
            AboutView(library: library)
        } else {
            HomeView(outline: library.outline) { category in
                sidebarSelection = .category(category)
            }
        }
    }

    @ViewBuilder
    private func detail(for id: Topic.ID?) -> some View {
        if let id, let topic = library.topic(id: id) {
            TopicDetailView(topic: topic, files: library.files(for: topic.id))
        } else {
            ContentUnavailableView("Choose a Topic", systemImage: "doc.text")
        }
    }

    private func title(for item: SidebarItem) -> String {
        switch item {
        case .home: "Home"
        case .about: "About"
        case .introduction: library.outline.introductionSection.title
        case .gettingStarted: library.outline.gettingStartedSection.title
        case .category(let id): category(id)?.title ?? ""
        }
    }

    private func subsections(for item: SidebarItem) -> [Subsection] {
        switch item {
        case .home, .about: []
        case .introduction: [Subsection(topics: library.outline.introduction)]
        case .gettingStarted: [Subsection(topics: library.outline.gettingStarted)]
        case .category(let id): category(id)?.subsections ?? []
        }
    }

    private func category(_ id: String) -> ContentCategory? {
        library.outline.groups.lazy.flatMap(\.categories).first { $0.id == id }
    }
}
