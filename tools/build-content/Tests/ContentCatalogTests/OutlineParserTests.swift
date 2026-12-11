import Testing
@testable import ContentCatalog

/// A cut-down README with each shape the real SAC README uses.
let fixtureREADME = """
![Swift Algorithm Club](Images/logo.png)

# Welcome to the Swift Algorithm Club!

Intro prose.

## Important links

[What are algorithms and data structures?](What%20are%20Algorithms.markdown) Pancakes!

[Big-O notation](Big-O%20Notation.markdown). We often say things like, "This algorithm is **O(n)**."

[How to contribute](https://github.com/raywenderlich/swift-algorithm-club/blob/master/.github/CONTRIBUTING.md). Report an issue.

## Where to start?

If you're new:

- [Stack](Stack/)
- [Binary Search](Binary%20Search/) and [Binary Search Tree](Binary%20Search%20Tree/)

## The algorithms

### Searching

- [Linear Search](Linear%20Search/). Find an element in an array.
- [Select Minimum / Maximum](Select%20Minimum%20Maximum). Find the minimum/maximum value in an array.
- [Rabin-Karp](Rabin-Karp/)  Faster search by using hashing.

### Sorting

It's fun to see how sorting algorithms work, but in practice you'll use `sort()`.

Basic sorts:

- [Insertion Sort](Insertion%20Sort/)

Bad sorting algorithms (don't use these!):

- [Bubble Sort](Bubble%20Sort/)
### Mathematics

- [CounterClockWise](/CounterClockWise/). Determining the area of a simple polygon.
- k-Nearest Neighbors

## Data structures

### Trees

- [Segment Tree](Segment%20Tree/). Can quickly compute a function over a portion of an array.
  - [Lazy Propagation](https://github.com/raywenderlich/swift-algorithm-club/tree/master/Segment%20Tree/LazyPropagation)
- [Single-Source Shortest Paths](Single-Source%20Shortest%20Paths%20(Weighted)/)
- [Shortest Path](Shortest%20Path%20%28Unweighted%29/) on an unweighted tree

## Puzzles

A lot of interview questions are puzzles. See [here](http://example.com/).

- [Two-Sum Problem](Two-Sum%20Problem/)

## Credits

Created by [someone](https://github.com/someone).
"""

struct OutlineParserTests {
    @Test func introductionSkipsContributingAndKeepsSubtitles() {
        let (outline, _) = OutlineParser.parse(fixtureREADME)
        #expect(outline.introduction.map(\.path) == ["What are Algorithms.markdown", "Big-O Notation.markdown"])
        #expect(outline.introduction.map(\.id) == ["what-are-algorithms", "big-o-notation"])
        #expect(outline.introduction[0].subtitle == "Pancakes!")
        #expect(outline.introduction[1].subtitle == "We often say things like, \"This algorithm is O(n).\"")
    }

    @Test func gettingStartedSplitsItemsWithTwoLinks() {
        let (outline, _) = OutlineParser.parse(fixtureREADME)
        #expect(outline.gettingStarted.map(\.path) == ["Stack", "Binary Search", "Binary Search Tree"])
        #expect(outline.gettingStarted.allSatisfy { $0.subtitle == nil })
    }

    @Test func groupsAndCategoriesFollowHeadings() {
        let (outline, _) = OutlineParser.parse(fixtureREADME)
        #expect(outline.groups.map(\.id) == ["the-algorithms", "data-structures", "puzzles"])
        #expect(outline.groups[0].categories.map(\.id) == ["searching", "sorting", "mathematics"])
        // Puzzles has a list straight under ##, so it becomes its own single category.
        #expect(outline.groups[2].categories.map(\.title) == ["Puzzles"])
        #expect(outline.groups[2].categories[0].subsections[0].topics.map(\.path) == ["Two-Sum Problem"])
    }

    @Test func subtitlesAndOddLinkForms() {
        let (outline, _) = OutlineParser.parse(fixtureREADME)
        let searching = outline.groups[0].categories[0].subsections[0].topics
        #expect(searching.map(\.path) == ["Linear Search", "Select Minimum Maximum", "Rabin-Karp"])
        #expect(searching[0].subtitle == "Find an element in an array.")
        #expect(searching[2].subtitle == "Faster search by using hashing.")

        let maths = outline.groups[0].categories[2].subsections[0].topics
        #expect(maths.map(\.path) == ["CounterClockWise"])
    }

    @Test func sortingSubsectionsComeFromColonParagraphs() {
        let (outline, _) = OutlineParser.parse(fixtureREADME)
        let sorting = outline.groups[0].categories[1]
        #expect(sorting.subsections.map(\.title) == ["Basic sorts", "Bad sorting algorithms (don't use these!)"])
        #expect(sorting.subsections.map { $0.topics.map(\.path) } == [["Insertion Sort"], ["Bubble Sort"]])
    }

    @Test func nestedRepoLinksAndParensResolveLocally() {
        let (outline, _) = OutlineParser.parse(fixtureREADME)
        let trees = outline.groups[1].categories[0].subsections[0].topics
        #expect(trees.map(\.path) == [
            "Segment Tree",
            "Segment Tree/LazyPropagation",
            "Single-Source Shortest Paths (Weighted)",
            "Shortest Path (Unweighted)",
        ])
        #expect(trees[1].id == "segment-tree-lazypropagation")
        #expect(trees[3].subtitle == "on an unweighted tree")
    }

    @Test func placeholdersAreNotes() {
        let (_, diagnostics) = OutlineParser.parse(fixtureREADME)
        #expect(!diagnostics.hasErrors)
        #expect(diagnostics.contains { $0.severity == .note && $0.message.contains("k-Nearest Neighbors") })
    }
}

struct LinkTargetTests {
    @Test(arguments: [
        ("Binary%20Search/", "Binary Search"),
        ("Select%20Minimum%20Maximum", "Select Minimum Maximum"),
        ("/CounterClockWise/", "CounterClockWise"),
        ("Shortest%20Path%20%28Unweighted%29/", "Shortest Path (Unweighted)"),
        ("Big-O%20Notation.markdown", "Big-O Notation.markdown"),
        ("https://github.com/raywenderlich/swift-algorithm-club/tree/master/Segment%20Tree/LazyPropagation", "Segment Tree/LazyPropagation"),
        ("https://github.com/kodecocodes/swift-algorithm-club/blob/master/Stack/README.markdown", "Stack/README.markdown"),
    ])
    func resolves(destination: String, expected: String) {
        #expect(LinkTarget.upstreamPath(destination) == expected)
    }

    @Test(arguments: [
        "http://elementsofprogramminginterviews.com/",
        "https://github.com/raywenderlich/swift-algorithm-club/blob/master/.github/CONTRIBUTING.md",
        ".github/CONTRIBUTING.md",
        "",
    ])
    func rejects(destination: String) {
        #expect(LinkTarget.upstreamPath(destination) == nil)
    }

    @Test func slugs() {
        #expect(Slug.make("Shortest Path (Unweighted)") == "shortest-path-unweighted")
        #expect(Slug.make("Big-O Notation.markdown") == "big-o-notation")
        #expect(Slug.make("3Sum and 4Sum") == "3sum-and-4sum")
        #expect(Slug.make("Where to start?") == "where-to-start")
    }
}
