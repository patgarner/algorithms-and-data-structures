import Foundation
import Testing
@testable import ContentCatalog

struct SizeBudgetTests {
    func makeBundle(_ files: [String: Int]) throws -> URL {
        let root = FileManager.default.temporaryDirectory.appending(path: "SizeBudgetTests-\(UUID().uuidString)")
        for (path, size) in files {
            let url = root.appending(path: path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(count: size).write(to: url)
        }
        return root
    }

    @Test func measuresTotalsByExtensionAndLargestFirst() throws {
        let bundle = try makeBundle(["a/index.md": 100, "a/Images/x.png": 3000, "b/Images/y.PNG": 2000, "manifest.json": 50])
        defer { try? FileManager.default.removeItem(at: bundle) }
        let report = SizeBudget.measure(bundle)
        #expect(report.totalBytes == 5150)
        #expect(report.bytesByExtension == ["png": 5000, "md": 100, "json": 50])
        #expect(report.files.map(\.path) == ["a/Images/x.png", "b/Images/y.PNG", "a/index.md", "manifest.json"])
    }

    @Test func withinBudgetIsClean() throws {
        let bundle = try makeBundle(["a/x.png": 900])
        defer { try? FileManager.default.removeItem(at: bundle) }
        #expect(SizeBudget(maxTotalBytes: 1000, maxFileBytes: 1000).check(SizeBudget.measure(bundle)).isEmpty)
    }

    @Test func overBudgetFails() throws {
        let bundle = try makeBundle(["a/big.gif": 800, "b/ok.png": 300])
        defer { try? FileManager.default.removeItem(at: bundle) }
        let diagnostics = SizeBudget(maxTotalBytes: 1000, maxFileBytes: 500).check(SizeBudget.measure(bundle))
        #expect(diagnostics.count == 2)
        #expect(diagnostics.allSatisfy { $0.severity == .error })
        #expect(diagnostics.contains { $0.message.contains("over its") })
        #expect(diagnostics.contains { $0.message.hasPrefix("a/big.gif is") })
    }

    @Test func generatedIndexesOnlyCountTowardsTheTotal() throws {
        let bundle = try makeBundle(["search-index.json": 800, "manifest.json": 700])
        defer { try? FileManager.default.removeItem(at: bundle) }
        #expect(SizeBudget(maxTotalBytes: 2000, maxFileBytes: 500).check(SizeBudget.measure(bundle)).isEmpty)
        #expect(SizeBudget(maxTotalBytes: 1000, maxFileBytes: 500).check(SizeBudget.measure(bundle)).count == 1)
    }

    @Test func formats() {
        #expect(SizeBudget.format(12_000_000) == "12.0 MB")
        #expect(SizeBudget.format(512 * 1024) == "512 KB")
    }
}
