import Foundation

/// Keeps `Content.bundle` small (docs/SPEC.md §6, "Size"). Measured 2026-12-11 at the first pin:
/// 9.0 MB on disk and 7.1 MB zipped. PNGs are 73% of it, and the largest file is 360 KB.
public struct SizeBudget: Sendable {
    /// Whole bundle, uncompressed.
    public var maxTotalBytes: Int
    /// Any one file. Catches an oversized image or GIF before it lands.
    public var maxFileBytes: Int

    public static let `default` = SizeBudget(maxTotalBytes: 12_000_000, maxFileBytes: 512 * 1024)

    static let generatedFiles: Set<String> = ["manifest.json", "search-index.json"]

    public init(maxTotalBytes: Int, maxFileBytes: Int) {
        self.maxTotalBytes = maxTotalBytes
        self.maxFileBytes = maxFileBytes
    }

    public struct Report: Sendable {
        public var totalBytes: Int
        /// Bytes per lowercased file extension ("png", "md", …; "" for none).
        public var bytesByExtension: [String: Int]
        /// Bundle-relative paths and sizes, largest first.
        public var files: [(path: String, bytes: Int)]
    }

    public static func measure(_ bundle: URL) -> Report {
        var total = 0
        var byExtension: [String: Int] = [:]
        var files: [(String, Int)] = []
        let base = bundle.standardizedFileURL.path(percentEncoded: false)
        let enumerator = FileManager.default.enumerator(at: bundle, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey])
        while let url = enumerator?.nextObject() as? URL {
            guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                  values.isRegularFile == true, let size = values.fileSize else { continue }
            var path = String(url.standardizedFileURL.path(percentEncoded: false).dropFirst(base.count))
            while path.hasPrefix("/") { path.removeFirst() }
            total += size
            byExtension[url.pathExtension.lowercased(), default: 0] += size
            files.append((path, size))
        }
        files.sort { $0.1 != $1.1 ? $0.1 > $1.1 : $0.0 < $1.0 }
        return Report(totalBytes: total, bytesByExtension: byExtension, files: files)
    }

    public func check(_ report: Report) -> [Diagnostic] {
        var diagnostics: [Diagnostic] = []
        if report.totalBytes > maxTotalBytes {
            diagnostics.append(.error("Content.bundle is \(Self.format(report.totalBytes)), over its \(Self.format(maxTotalBytes)) budget. Recompress images, or raise the budget in SizeBudget.swift and docs/SPEC.md §6"))
        }
        // The per-file cap is for content (images, articles, sources). The generated indexes grow with
        // the whole catalogue and only count towards the total.
        for file in report.files where file.bytes > maxFileBytes && !Self.generatedFiles.contains(file.path) {
            diagnostics.append(.error("\(file.path) is \(Self.format(file.bytes)), over the \(Self.format(maxFileBytes)) per-file budget. Shrink it in the overlay"))
        }
        return diagnostics
    }

    public static func format(_ bytes: Int) -> String {
        bytes >= 1_000_000 ? String(format: "%.1f MB", Double(bytes) / 1_000_000) : String(format: "%.0f KB", Double(bytes) / 1024)
    }
}
