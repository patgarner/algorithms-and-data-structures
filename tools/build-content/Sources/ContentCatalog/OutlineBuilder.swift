import Foundation

/// What's on disk in the upstream checkout, as far as the outline needs to know.
public struct UpstreamTree: Sendable {
    private enum Storage: Sendable {
        case directories([URL])
        case memory(Set<String>)
    }

    private let storage: Storage
    /// Non-hidden top-level folders: every one must be a topic or be ignored in the catalogue.
    public let topLevelFolders: [String]

    /// Reads the checkout at `root`.
    public init(root: URL) throws {
        try self.init(roots: [root])
    }

    /// Reads several roots as one tree: upstream plus the overlay, whose new folders are topics too.
    public init(roots: [URL]) throws {
        storage = .directories(roots)
        var folders = Set<String>()
        for root in roots {
            let entries = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])
            for url in entries {
                let name = url.lastPathComponent
                if !name.hasPrefix("."), (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                    folders.insert(name)
                }
            }
        }
        topLevelFolders = folders.sorted()
    }

    /// An in-memory tree for tests. `paths` are files and folders relative to the root.
    public init(paths: Set<String>) {
        storage = .memory(paths)
        topLevelFolders = Set(paths.compactMap { path in
            let parts = path.split(separator: "/", maxSplits: 1)
            // A top-level entry is a folder if it has children or no extension.
            guard parts.count == 2 || !path.contains(".") else { return nil }
            return String(parts[0])
        }).filter { !$0.hasPrefix(".") }.sorted()
    }

    public func contains(_ path: String) -> Bool {
        switch storage {
        case .directories(let roots):
            roots.contains { FileManager.default.fileExists(atPath: $0.appending(path: path).path(percentEncoded: false)) }
        case .memory(let paths):
            paths.contains(path) || paths.contains { $0.hasPrefix(path + "/") }
        }
    }
}

/// Builds the merged outline: README outline + `catalog.yml`, checked against the upstream tree
/// (docs/SPEC.md §6, step 4, first bullet).
public enum OutlineBuilder {
    public static func build(readme: String, catalog: Catalog, upstream: UpstreamTree) -> (Outline, [Diagnostic]) {
        var (outline, diagnostics) = OutlineParser.parse(readme)

        for topic in outline.allTopics where !upstream.contains(topic.path) {
            diagnostics.append(.error("README links to \"\(topic.path)\" (\(topic.title)), which isn't in upstream"))
        }

        applySections(catalog, to: &outline)
        applyGroups(catalog.groups ?? [:], to: &outline, diagnostics: &diagnostics)
        applyCategories(catalog.categories ?? [:], to: &outline, upstream: upstream, diagnostics: &diagnostics)

        // Coverage is checked before anything is hidden: a hidden topic or category is still accounted for.
        checkCoverage(of: outline, ignore: catalog.ignore ?? [], upstream: upstream, diagnostics: &diagnostics)

        let hiddenCategories = Set((catalog.categories ?? [:]).filter { $0.value.hidden == true }.keys)
        for g in outline.groups.indices {
            outline.groups[g].categories.removeAll { hiddenCategories.contains($0.id) }
        }
        applyTopics(catalog.topics ?? [:], to: &outline, diagnostics: &diagnostics)

        for group in outline.groups {
            for category in group.categories where category.subsections.allSatisfy(\.topics.isEmpty) {
                diagnostics.append(.warning("Category \"\(category.id)\" has no topics"))
            }
        }
        return (outline, diagnostics)
    }

    private static func applyGroups(_ entries: [String: Catalog.GroupEntry], to outline: inout Outline, diagnostics: inout [Diagnostic]) {
        for (id, entry) in entries.sorted(by: { $0.key < $1.key }) {
            guard let index = outline.groups.firstIndex(where: { $0.id == id }) else {
                diagnostics.append(.error("catalog.yml: unknown group \"\(id)\". Groups: \(outline.groups.map(\.id).joined(separator: ", "))"))
                continue
            }
            if let title = entry.title { outline.groups[index].title = title }
            if let shortTitle = entry.shortTitle { outline.groups[index].shortTitle = shortTitle }
            if let icon = entry.icon { outline.groups[index].icon = icon }
        }
    }

    private static func applySections(_ catalog: Catalog, to outline: inout Outline) {
        if let entry = catalog.introduction {
            if let title = entry.title { outline.introductionSection.title = title }
            if let icon = entry.icon { outline.introductionSection.icon = icon }
        }
        if let entry = catalog.gettingStarted {
            if let title = entry.title { outline.gettingStartedSection.title = title }
            if let icon = entry.icon { outline.gettingStartedSection.icon = icon }
        }
    }

    /// Every icon in the outline, with where it's used, for checking against SF Symbols.
    public static func icons(in outline: Outline) -> [(icon: String, usedBy: String)] {
        var result: [(String, String)] = []
        if let icon = outline.introductionSection.icon { result.append((icon, "introduction")) }
        if let icon = outline.gettingStartedSection.icon { result.append((icon, "gettingStarted")) }
        for group in outline.groups {
            if let icon = group.icon { result.append((icon, "group \(group.id)")) }
            for category in group.categories {
                if let icon = category.icon { result.append((icon, "category \(category.id)")) }
            }
        }
        var seen = Set<String>()
        for topic in outline.allTopics where seen.insert(topic.path).inserted {
            if let icon = topic.icon { result.append((icon, "topic \(topic.path)")) }
        }
        return result
    }

    private static func applyCategories(_ entries: [String: Catalog.CategoryEntry], to outline: inout Outline, upstream: UpstreamTree, diagnostics: inout [Diagnostic]) {
        // Sorted so that new categories land in a stable order.
        for (id, entry) in entries.sorted(by: { $0.key < $1.key }) {
            var location = locate(category: id, in: outline)
            if location == nil {
                guard let groupID = entry.group, let title = entry.title else {
                    diagnostics.append(.error("catalog.yml: category \"\(id)\" isn't in the README, so it needs both group and title"))
                    continue
                }
                guard let groupIndex = outline.groups.firstIndex(where: { $0.id == groupID }) else {
                    diagnostics.append(.error("catalog.yml: category \"\(id)\" names unknown group \"\(groupID)\""))
                    continue
                }
                outline.groups[groupIndex].categories.append(ContentCategory(id: id, title: title))
                location = (groupIndex, outline.groups[groupIndex].categories.count - 1)
            } else if let groupID = entry.group, outline.groups[location!.group].id != groupID {
                diagnostics.append(.error("catalog.yml: category \"\(id)\" is in group \"\(outline.groups[location!.group].id)\" in the README, not \"\(groupID)\""))
            }
            guard let (g, c) = location else { continue }

            if let title = entry.title { outline.groups[g].categories[c].title = title }
            if let shortTitle = entry.shortTitle { outline.groups[g].categories[c].shortTitle = shortTitle }
            if let icon = entry.icon { outline.groups[g].categories[c].icon = icon }

            for added in entry.topics ?? [] {
                guard upstream.contains(added.path) else {
                    diagnostics.append(.error("catalog.yml: category \"\(id)\" adds \"\(added.path)\", which isn't in upstream"))
                    continue
                }
                let title = added.title ?? String(added.path.split(separator: "/").last ?? Substring(added.path))
                let topic = Topic(path: added.path, title: title)
                var subsections = outline.groups[g].categories[c].subsections
                if let name = added.subsection {
                    if let s = subsections.firstIndex(where: { $0.title == name }) {
                        subsections[s].topics.append(topic)
                    } else {
                        subsections.append(Subsection(title: name, topics: [topic]))
                    }
                } else if let s = subsections.lastIndex(where: { $0.title == nil }) {
                    subsections[s].topics.append(topic)
                } else {
                    subsections.append(Subsection(topics: [topic]))
                }
                outline.groups[g].categories[c].subsections = subsections
            }
        }
    }

    private static func locate(category id: String, in outline: Outline) -> (group: Int, category: Int)? {
        for (g, group) in outline.groups.enumerated() {
            if let c = group.categories.firstIndex(where: { $0.id == id }) { return (g, c) }
        }
        return nil
    }

    private static func checkCoverage(of outline: Outline, ignore: [String], upstream: UpstreamTree, diagnostics: inout [Diagnostic]) {
        let covered = Set(outline.allTopics.map { String($0.path.split(separator: "/").first ?? "") })
        let ignored = Set(ignore)
        let folders = Set(upstream.topLevelFolders)

        for name in ignore.sorted() {
            if !folders.contains(name) {
                diagnostics.append(.error("catalog.yml: ignore lists \"\(name)\", which isn't an upstream folder"))
            } else if covered.contains(name) {
                diagnostics.append(.error("catalog.yml: ignore lists \"\(name)\", but it's a topic in the outline"))
            }
        }
        for name in upstream.topLevelFolders where !covered.contains(name) && !ignored.contains(name) {
            diagnostics.append(.error("Upstream folder \"\(name)\" is in neither the README nor catalog.yml. Add it to a category's topics, or to ignore"))
        }
    }

    private static func applyTopics(_ entries: [String: Catalog.TopicEntry], to outline: inout Outline, diagnostics: inout [Diagnostic]) {
        let known = Set(outline.allTopics.map(\.path))
        for (path, entry) in entries.sorted(by: { $0.key < $1.key }) {
            guard known.contains(path) else {
                diagnostics.append(.error("catalog.yml: topic \"\(path)\" isn't in the outline. Add it to a category first"))
                continue
            }
            for related in entry.related ?? [] where !known.contains(related) {
                diagnostics.append(.error("catalog.yml: topic \"\(path)\" is related to \"\(related)\", which isn't in the outline"))
            }
        }

        func apply(_ topics: inout [Topic]) {
            topics.removeAll { entries[$0.path]?.hidden == true }
            for i in topics.indices {
                guard let entry = entries[topics[i].path] else { continue }
                if let v = entry.title { topics[i].title = v }
                if let v = entry.subtitle { topics[i].subtitle = v }
                if let v = entry.shortTitle { topics[i].shortTitle = v }
                if let v = entry.icon { topics[i].icon = v }
                if let v = entry.tags { topics[i].tags = v }
                if let v = entry.difficulty { topics[i].difficulty = v }
                if let v = entry.complexity { topics[i].complexity = v }
                if let v = entry.related { topics[i].related = v }
            }
        }

        apply(&outline.introduction)
        apply(&outline.gettingStarted)
        for g in outline.groups.indices {
            for c in outline.groups[g].categories.indices {
                for s in outline.groups[g].categories[c].subsections.indices {
                    apply(&outline.groups[g].categories[c].subsections[s].topics)
                }
            }
        }
    }
}
