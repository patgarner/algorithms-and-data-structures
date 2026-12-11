import ContentKit
import SwiftUI

/// What the sidebar can select: the two fixed sections, or a category by id.
enum SidebarItem: Hashable {
    case introduction
    case gettingStarted
    case category(String)
}

/// Sidebar → topic list → detail.
///
/// This is UIKit's triple-column `UISplitViewController` (AppKit's `NSSplitViewController` with a
/// sidebar item). In SwiftUI the columns are driven by selection bindings instead of `show(_:sender:)`,
/// and on compact width the split view collapses into a navigation stack by itself: the selections
/// become the push/pop state, so there's no separate iPhone code path.
struct BrowserView: View {
    let library: ContentLibrary

    @State private var sidebarSelection: SidebarItem?
    @State private var topicSelection: Topic.ID?

    var body: some View {
        NavigationSplitView {
            SidebarView(outline: library.outline, selection: $sidebarSelection)
        } content: {
            if let sidebarSelection {
                TopicListView(
                    title: title(for: sidebarSelection),
                    subsections: subsections(for: sidebarSelection),
                    selection: $topicSelection
                )
            } else {
                ContentUnavailableView("Choose a Section", systemImage: "sidebar.left")
            }
        } detail: {
            if let topicSelection, let topic = library.topic(id: topicSelection) {
                TopicDetailView(topic: topic, files: library.files(for: topic.id))
            } else {
                ContentUnavailableView("Choose a Topic", systemImage: "doc.text")
            }
        }
        .onChange(of: sidebarSelection) {
            topicSelection = nil
        }
    }

    private func title(for item: SidebarItem) -> String {
        switch item {
        case .introduction: library.outline.introductionSection.title
        case .gettingStarted: library.outline.gettingStartedSection.title
        case .category(let id): category(id)?.title ?? ""
        }
    }

    private func subsections(for item: SidebarItem) -> [Subsection] {
        switch item {
        case .introduction: [Subsection(topics: library.outline.introduction)]
        case .gettingStarted: [Subsection(topics: library.outline.gettingStarted)]
        case .category(let id): category(id)?.subsections ?? []
        }
    }

    private func category(_ id: String) -> ContentCategory? {
        library.outline.groups.lazy.flatMap(\.categories).first { $0.id == id }
    }
}
