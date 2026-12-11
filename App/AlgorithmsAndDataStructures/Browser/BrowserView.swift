import ContentKit
import SwiftUI

/// What the sidebar can select: Home, the two fixed sections, or a category by id.
enum SidebarItem: Hashable {
    case home
    case introduction
    case gettingStarted
    case category(String)
}

/// A topic pushed onto Home's navigation stack.
struct TopicRoute: Hashable {
    let id: Topic.ID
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
struct BrowserView: View {
    let library: ContentLibrary

    @State private var sidebarSelection: SidebarItem? = .home
    @State private var topicSelection: Topic.ID?
    @State private var homePath: [TopicRoute] = []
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
            homePath = []
            compactColumn = isHome ? .detail : .content
        }
    }

    private var sidebar: some View {
        SidebarView(outline: library.outline, selection: $sidebarSelection)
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
