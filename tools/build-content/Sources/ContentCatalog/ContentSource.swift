import Foundation

/// Reads content with `content/overlay` layered over `content/upstream` (docs/SPEC.md §6, step 4).
///
/// For an upstream-relative `path`:
/// - `overlay/<path>` replaces the upstream file, or adds a new one (new topics live only in the overlay).
/// - `overlay/<path>.patch` (a unified diff) is applied to the upstream file. Keeps corrections reviewable.
public struct ContentSource: Sendable {
    public let upstream: URL
    public let overlay: URL?

    public init(upstream: URL, overlay: URL?) {
        self.upstream = upstream
        if let overlay, FileManager.default.fileExists(atPath: overlay.path(percentEncoded: false)) {
            self.overlay = overlay
        } else {
            self.overlay = nil
        }
    }

    /// The roots that make up the tree, for `UpstreamTree(roots:)`.
    public var roots: [URL] { [upstream] + (overlay.map { [$0] } ?? []) }

    public func exists(_ path: String) -> Bool {
        roots.contains { Self.fileExists($0, path) }
    }

    public func isDirectory(_ path: String) -> Bool {
        roots.contains { root in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: Self.url(root, path).path(percentEncoded: false), isDirectory: &isDirectory) && isDirectory.boolValue
        }
    }

    /// The file's bytes after the overlay is applied.
    public func read(_ path: String) throws -> Data {
        if let overlay {
            if Self.fileExists(overlay, path), !isDirectory(path) {
                return try Data(contentsOf: Self.url(overlay, path))
            }
            let patch = Self.url(overlay, path + ".patch")
            if FileManager.default.fileExists(atPath: patch.path(percentEncoded: false)) {
                return try Self.apply(patch: patch, to: Self.url(upstream, path))
            }
        }
        return try Data(contentsOf: Self.url(upstream, path))
    }

    /// Whether the overlay changes this file (replacement or patch).
    public func isOverridden(_ path: String) -> Bool {
        guard let overlay else { return false }
        return Self.fileExists(overlay, path) || Self.fileExists(overlay, path + ".patch")
    }

    /// Every file under `folder` (recursive), as root-relative paths. Hidden entries and `.patch` files are skipped.
    public func files(under folder: String) -> [String] {
        var result = Set<String>()
        for root in roots {
            let base = Self.url(root, folder)
            guard let enumerator = FileManager.default.enumerator(at: base, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else { continue }
            let basePath = base.standardizedFileURL.path(percentEncoded: false)
            for case let url as URL in enumerator {
                guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
                let full = url.standardizedFileURL.path(percentEncoded: false)
                guard full.hasPrefix(basePath) else { continue }
                var relative = String(full.dropFirst(basePath.count))
                while relative.hasPrefix("/") { relative.removeFirst() }
                if root == overlay, relative.hasSuffix(".patch") { continue }
                result.insert(folder.isEmpty ? relative : folder + "/" + relative)
            }
        }
        return result.sorted()
    }

    /// The topic's README, whatever its case or extension (`README.markdown`, `Readme.md`, …).
    public func readme(in folder: String) -> String? {
        let candidates = files(under: folder).filter { path in
            let name = path.dropFirst(folder.count + 1)
            guard !name.contains("/") else { return false }
            let lower = name.lowercased()
            return lower == "readme.markdown" || lower == "readme.md"
        }
        return candidates.first
    }

    private static func url(_ root: URL, _ path: String) -> URL {
        path.isEmpty ? root : root.appending(path: path)
    }

    private static func fileExists(_ root: URL, _ path: String) -> Bool {
        FileManager.default.fileExists(atPath: url(root, path).path(percentEncoded: false))
    }

    private static func apply(patch: URL, to original: URL) throws -> Data {
        let output = FileManager.default.temporaryDirectory.appending(path: "build-content-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: output) }
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/patch")
        process.arguments = ["--silent", "--force", "--output", output.path(percentEncoded: false), original.path(percentEncoded: false), patch.path(percentEncoded: false)]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw ContentError.patchFailed(patch.lastPathComponent)
        }
        return try Data(contentsOf: output)
    }
}

public enum ContentError: Error, CustomStringConvertible {
    case patchFailed(String)

    public var description: String {
        switch self {
        case .patchFailed(let name): "overlay patch \(name) doesn't apply to upstream"
        }
    }
}
