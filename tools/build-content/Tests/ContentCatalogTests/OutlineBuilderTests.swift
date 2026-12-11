import Testing
@testable import ContentCatalog

/// Upstream files matching `fixtureREADME`, plus `extra` top-level folders.
func fixtureTree(extra: [String] = []) -> UpstreamTree {
    let folders = [
        "Stack", "Binary Search", "Binary Search Tree", "Linear Search", "Select Minimum Maximum", "Rabin-Karp",
        "Insertion Sort", "Bubble Sort", "CounterClockWise", "Segment Tree", "Single-Source Shortest Paths (Weighted)",
        "Shortest Path (Unweighted)", "Two-Sum Problem",
    ] + extra
    var paths = Set(folders.map { "\($0)/README.markdown" })
    paths.insert("Segment Tree/LazyPropagation/README.markdown")
    paths.insert("What are Algorithms.markdown")
    paths.insert("Big-O Notation.markdown")
    paths.insert("Images/logo.png")
    paths.insert(".github/CONTRIBUTING.md")
    return UpstreamTree(paths: paths)
}

let baseCatalog = Catalog(ignore: ["Images"])

struct OutlineBuilderTests {
    @Test func cleanFixtureHasNoErrors() {
        let (_, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: baseCatalog, upstream: fixtureTree())
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
    }

    @Test func upstreamFolderInNeitherReadmeNorCatalogFails() {
        let (_, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: baseCatalog, upstream: fixtureTree(extra: ["AVL Tree"]))
        #expect(diagnostics.contains { $0.severity == .error && $0.message.contains("\"AVL Tree\" is in neither") })
    }

    @Test func catalogCanPlaceAMissingTopic() {
        var catalog = baseCatalog
        catalog.categories = ["trees": .init(topics: [.init(path: "AVL Tree")])]
        let (outline, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree(extra: ["AVL Tree"]))
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
        let trees = outline.groups[1].categories[0].subsections[0].topics
        #expect(trees.last?.path == "AVL Tree")
        #expect(trees.last?.title == "AVL Tree")
    }

    @Test func catalogCanAddToASubsection() {
        var catalog = baseCatalog
        catalog.categories = ["sorting": .init(topics: [
            .init(path: "Shell Sort", subsection: "Basic sorts"),
            .init(path: "Bogo Sort", title: "Bogosort", subsection: "Joke sorts"),
        ])]
        let (outline, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree(extra: ["Shell Sort", "Bogo Sort"]))
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
        let sorting = outline.groups[0].categories[1]
        #expect(sorting.subsections.map(\.title) == ["Basic sorts", "Bad sorting algorithms (don't use these!)", "Joke sorts"])
        #expect(sorting.subsections[0].topics.map(\.path) == ["Insertion Sort", "Shell Sort"])
        #expect(sorting.subsections[2].topics.map(\.title) == ["Bogosort"])
    }

    @Test func ignoreMustNameARealNonTopicFolder() {
        let catalog = Catalog(ignore: ["Images", "Nope", "Stack"])
        let (_, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree())
        let errors = diagnostics.filter { $0.severity == .error }.map(\.message)
        #expect(errors.contains { $0.contains("\"Nope\", which isn't an upstream folder") })
        #expect(errors.contains { $0.contains("\"Stack\", but it's a topic") })
    }

    @Test func readmeLinkToMissingFolderFails() {
        let tree = UpstreamTree(paths: ["Stack/README.markdown"])
        let (_, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: Catalog(), upstream: tree)
        #expect(diagnostics.contains { $0.severity == .error && $0.message.contains("\"Rabin-Karp\"") })
    }

    @Test func topicOverridesApplyEverywhere() {
        var catalog = baseCatalog
        catalog.topics = [
            "Stack": .init(shortTitle: "Stack", tags: ["lifo"], difficulty: .beginner, complexity: .init(time: "O(1)", space: "O(n)"), related: ["Two-Sum Problem"]),
            "Rabin-Karp": .init(subtitle: "Faster search with a rolling hash."),
        ]
        let (outline, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree())
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
        let stack = outline.gettingStarted[0]
        #expect(stack.tags == ["lifo"])
        #expect(stack.difficulty == .beginner)
        #expect(stack.complexity == Complexity(time: "O(1)", space: "O(n)"))
        #expect(outline.groups[0].categories[0].subsections[0].topics[2].subtitle == "Faster search with a rolling hash.")
    }

    @Test func hiddenTopicIsRemovedButStillCovered() {
        var catalog = baseCatalog
        catalog.topics = ["Bubble Sort": .init(hidden: true)]
        let (outline, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree())
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
        #expect(!outline.allTopics.contains { $0.path == "Bubble Sort" })
    }

    @Test func unknownTopicAndRelatedFail() {
        var catalog = baseCatalog
        catalog.topics = ["Nope": .init(), "Stack": .init(related: ["Also Nope"])]
        let (_, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree())
        let errors = diagnostics.filter { $0.severity == .error }.map(\.message)
        #expect(errors.contains { $0.contains("topic \"Nope\" isn't in the outline") })
        #expect(errors.contains { $0.contains("related to \"Also Nope\"") })
    }

    @Test func newCategoryNeedsGroupAndTitle() {
        var catalog = baseCatalog
        catalog.categories = [
            "ropes": .init(group: "data-structures", title: "Ropes"),
            "orphan": .init(title: "Orphan"),
        ]
        let (outline, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree())
        #expect(outline.groups[1].categories.map(\.id) == ["trees", "ropes"])
        #expect(diagnostics.contains { $0.severity == .error && $0.message.contains("\"orphan\" isn't in the README") })
    }

    @Test func groupAndCategoryOverrides() {
        var catalog = baseCatalog
        catalog.groups = ["the-algorithms": .init(title: "Algorithms")]
        catalog.categories = ["searching": .init(shortTitle: "Search", icon: "magnifyingglass"), "mathematics": .init(hidden: true)]
        let (outline, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree())
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
        #expect(outline.groups[0].title == "Algorithms")
        #expect(outline.groups[0].categories.map(\.id) == ["searching", "sorting"])
        #expect(outline.groups[0].categories[0].icon == "magnifyingglass")
    }

    @Test func sectionGroupAndTopicIcons() {
        var catalog = baseCatalog
        catalog.introduction = .init(icon: "book")
        catalog.gettingStarted = .init(title: "Start Here", icon: "figure.walk")
        catalog.groups = ["puzzles": .init(shortTitle: "Puzzles", icon: "puzzlepiece")]
        catalog.categories = ["searching": .init(icon: "magnifyingglass")]
        catalog.topics = ["Big-O Notation.markdown": .init(shortTitle: "Big O", icon: "chart.xyaxis.line"), "Stack": .init(icon: "square.stack")]
        let (outline, diagnostics) = OutlineBuilder.build(readme: fixtureREADME, catalog: catalog, upstream: fixtureTree())
        #expect(!diagnostics.hasErrors, "\(diagnostics)")
        #expect(outline.introductionSection == ContentSection(title: "Introduction", icon: "book"))
        #expect(outline.gettingStartedSection == ContentSection(title: "Start Here", icon: "figure.walk"))
        #expect(outline.groups[2].icon == "puzzlepiece")
        #expect(outline.introduction[1].shortTitle == "Big O")
        #expect(outline.introduction[1].icon == "chart.xyaxis.line")

        // Stack is in Getting Started only here; listed once.
        let icons = OutlineBuilder.icons(in: outline)
        #expect(icons.map(\.icon) == ["book", "figure.walk", "magnifyingglass", "puzzlepiece", "chart.xyaxis.line", "square.stack"])
        #expect(icons.last?.usedBy == "topic Stack")
    }

    @Test func catalogDecodesFromYAML() throws {
        let yaml = """
        ignore: [Images]
        categories:
          trees:
            icon: tree
            topics:
              - path: AVL Tree
        topics:
          Stack:
            difficulty: beginner
            complexity: { time: O(1), space: O(n) }
        """
        let catalog = try Catalog.decode(yaml: yaml)
        #expect(catalog.ignore == ["Images"])
        #expect(catalog.categories?["trees"]?.topics?.first?.path == "AVL Tree")
        #expect(catalog.topics?["Stack"]?.difficulty == .beginner)
        #expect(try Catalog.decode(yaml: "# nothing yet\n") == Catalog())
    }
}
