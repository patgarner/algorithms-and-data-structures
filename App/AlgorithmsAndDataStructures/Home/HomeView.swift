import ContentKit
import SwiftUI

/// The launch screen, built from the merged catalogue (#14): the intro articles, the Getting Started
/// topics, then each group's categories as tiles.
///
/// Topics push onto Home's own navigation stack (`TopicRoute`). Category tiles hand the choice back
/// to the browser, which selects that category in the sidebar.
struct HomeView: View {
    let outline: Outline
    let selectCategory: (ContentCategory.ID) -> Void

    @ScaledMetric(relativeTo: .body) private var cardWidth = 170.0
    @ScaledMetric(relativeTo: .body) private var tileWidth = 150.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                header

                HomeSection(title: outline.introductionSection.title, icon: outline.introductionSection.icon) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: cardWidth), spacing: 12)], spacing: 12) {
                        ForEach(outline.introduction) { topic in
                            NavigationLink(value: TopicRoute(id: topic.id)) {
                                IntroCard(topic: topic)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HomeSection(title: outline.gettingStartedSection.title, icon: outline.gettingStartedSection.icon) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: 12)], spacing: 12) {
                        ForEach(outline.gettingStarted) { topic in
                            NavigationLink(value: TopicRoute(id: topic.id)) {
                                Tile(title: topic.shortTitle ?? topic.title, systemImage: topic.icon, detail: nil)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                ForEach(outline.groups) { group in
                    HomeSection(title: group.title, icon: group.icon) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: tileWidth), spacing: 12)], spacing: 12) {
                            ForEach(group.categories) { category in
                                Button {
                                    selectCategory(category.id)
                                } label: {
                                    Tile(
                                        title: category.shortTitle ?? category.title,
                                        systemImage: category.icon ?? "folder",
                                        detail: Self.topicCount(category)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: 1000, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Home")
        #if os(iOS)
        // The app's name is the header, so a large "Home" above it would be a second heading.
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Algorithms & Data Structures")
                .font(.title.bold())
            Text("Swift Algorithm Club articles with their Swift implementations, all available offline.")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    static func topicCount(_ category: ContentCategory) -> String {
        let count = Set(category.subsections.flatMap { $0.topics.map(\.id) }).count
        return count == 1 ? "1 topic" : "\(count) topics"
    }
}

private struct HomeSection<Content: View>: View {
    let title: String
    let icon: String?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label {
                Text(title)
            } icon: {
                if let icon { Image(systemName: icon) }
            }
            .font(.title2.bold())
            .accessibilityAddTraits(.isHeader)
            content
        }
    }
}

/// An intro article: its icon, title and the README's one-line subtitle.
private struct IntroCard: View {
    let topic: Topic

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: topic.icon ?? "doc.text")
                .font(.title)
                .foregroundStyle(.tint)
            // The full title: cards have room, and the short titles ("Pancakes!") read as jokes
            // without the article's name.
            Text(topic.title)
                .font(.headline)
            if let subtitle = topic.subtitle, subtitle != topic.title {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(3, reservesSpace: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.fill.tertiary, in: .rect(cornerRadius: 16))
        .contentShape(.rect(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(topic.title)
        .accessibilityHint(topic.subtitle ?? "")
    }
}

/// A Getting Started topic or a category.
private struct Tile: View {
    let title: String
    let systemImage: String?
    let detail: String?

    /// One height for every icon, so tiles in a row line up whatever the symbol's shape.
    @ScaledMetric(relativeTo: .title3) private var iconHeight = 28.0

    // Icon above the title, so the title gets the tile's full width: beside the icon,
    // "Compression" hyphenated on iPhone.
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(height: iconHeight, alignment: .bottomLeading)
            }
            Text(title)
                .font(.headline)
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.tertiary, in: .rect(cornerRadius: 12))
        .contentShape(.rect(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}
