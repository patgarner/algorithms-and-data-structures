import ContentKit
import SwiftUI

struct TopicListView: View {
    let title: String
    let subsections: [Subsection]
    @Binding var selection: Topic.ID?

    var body: some View {
        List(selection: $selection) {
            ForEach(Array(subsections.enumerated()), id: \.offset) { _, subsection in
                if let header = subsection.title {
                    Section(header) { rows(subsection.topics) }
                } else {
                    rows(subsection.topics)
                }
            }
        }
        .navigationTitle(title)
        #if os(macOS)
        .navigationSplitViewColumnWidth(min: 240, ideal: 300)
        #endif
    }

    private func rows(_ topics: [Topic]) -> some View {
        ForEach(topics) { topic in
            TopicRow(topic: topic)
                .tag(topic.id)
        }
    }
}

struct TopicRow: View {
    let topic: Topic

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label {
                Text(topic.title)
            } icon: {
                if let icon = topic.icon {
                    Image(systemName: icon)
                }
            }
            .labelStyle(.titleAndIcon)
            if let subtitle = topic.subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
