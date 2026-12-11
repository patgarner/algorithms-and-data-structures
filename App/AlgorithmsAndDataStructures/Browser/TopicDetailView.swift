import ContentKit
import SwiftUI

/// The detail column for a topic: its article. The Code view (#16) will join it here.
struct TopicDetailView: View {
    let library: ContentLibrary
    let topic: Topic
    var fragment: String?
    let openLink: (ArticleLink) -> Void

    var body: some View {
        ArticleView(library: library, topic: topic, fragment: fragment, openLink: openLink)
            .navigationTitle(topic.title)
            #if os(iOS)
            // The article starts with its own large heading.
            .navigationBarTitleDisplayMode(.inline)
            #endif
    }
}
