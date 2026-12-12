import ContentKit
import SwiftUI

/// Every article's byline, as the article gives it, searchable by topic or name.
struct AuthorsView: View {
    let credits: [TopicCredit]
    let uncreditedCount: Int

    @State private var query = ""

    private var filtered: [TopicCredit] {
        credits.filter { $0.matches(query) }
    }

    var body: some View {
        List {
            Section {
                ForEach(filtered) { credit in
                    NavigationLink(value: TopicRoute(id: credit.id)) {
                        AuthorRow(credit: credit)
                    }
                }
            } footer: {
                if query.isEmpty, uncreditedCount > 0 {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(uncreditedCount) articles have no byline. Their authors are among the Swift Algorithm Club's contributors.")
                        Link("All Contributors", destination: ProjectLinks.swiftAlgorithmClubContributors)
                    }
                }
            }
        }
        .overlay {
            if filtered.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, prompt: "Topic or author")
        .navigationTitle("Article Authors")
    }
}

private struct AuthorRow: View {
    let credit: TopicCredit

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(credit.title)
                .font(.headline)
            Text(credit.credit)
                .font(.callout)
                .foregroundStyle(.secondary)
            if credit.corrected {
                Label("Corrected in this app", systemImage: "pencil")
                    .font(.caption)
                    .foregroundStyle(.tint)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}
