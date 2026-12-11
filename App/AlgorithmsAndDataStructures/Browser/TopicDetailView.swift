import ContentKit
import SwiftUI

/// Placeholder detail until the article view (#15) and code view (#16) land: shows what the
/// manifest knows about the topic, so the shell can be checked end to end.
struct TopicDetailView: View {
    let topic: Topic
    let files: TopicFiles?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let subtitle = topic.subtitle {
                    Text(subtitle)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                if let files {
                    LabeledContent("Swift sources", value: files.code.count, format: .number)
                    LabeledContent("Images and files", value: files.assets.count, format: .number)
                    if let credit = files.credit {
                        Text(credit)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                ContentUnavailableView(
                    "Article View Coming Soon",
                    systemImage: "doc.richtext",
                    description: Text("The article and its code will appear here.")
                )
                .padding(.top, 24)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle(topic.title)
    }
}
