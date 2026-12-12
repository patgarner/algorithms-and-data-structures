import Foundation

/// One article's byline, for the About screen's list of article authors.
public struct TopicCredit: Identifiable, Hashable, Sendable {
    public var id: Topic.ID
    public var title: String
    /// The byline as the article gives it ("Written for Swift Algorithm Club by …").
    public var credit: String
    /// True when this app's overlay changed the article, so the byline isn't the whole story.
    public var corrected: Bool

    public init(id: Topic.ID, title: String, credit: String, corrected: Bool) {
        self.id = id
        self.title = title
        self.credit = credit
        self.corrected = corrected
    }

    /// Case- and diacritic-insensitive match on the title or the byline. An empty query matches everything.
    public func matches(_ query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        return title.range(of: query, options: options) != nil || credit.range(of: query, options: options) != nil
    }
}

extension ContentLibrary {
    /// Every topic whose article has a byline, ordered by title.
    public var topicCredits: [TopicCredit] {
        manifest.topics.compactMap { id, files in
            guard let credit = files.credit, let topic = topic(id: id) else { return nil }
            return TopicCredit(id: id, title: topic.title, credit: credit, corrected: files.corrected)
        }
        .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    /// How many topics have no byline to show.
    public var uncreditedTopicCount: Int {
        manifest.topics.values.count { $0.credit == nil }
    }
}
