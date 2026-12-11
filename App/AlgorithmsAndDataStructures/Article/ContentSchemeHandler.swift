import ContentKit
import Foundation
import UniformTypeIdentifiers
import WebKit

/// Serves `ads-content://bundle/…` from `Content.bundle`, and `/_reader/…` from the app's resources.
///
/// This is `WKURLSchemeHandler` in its SwiftUI-era form: instead of `start`/`stop` callbacks on a
/// `WKURLSchemeTask`, `reply(for:)` returns an async sequence of response-then-data, and cancelling
/// the load cancels the sequence. A missing file throws, so the page's load fails visibly instead of
/// spinning. Nothing here can reach the network.
nonisolated struct ContentSchemeHandler: URLSchemeHandler, Sendable {
    let bundleURL: URL
    let readerURL: URL

    func reply(for request: URLRequest) -> AsyncThrowingStream<URLSchemeTaskResult, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard let url = request.url, let file = fileURL(for: url) else {
                        throw URLError(.fileDoesNotExist, userInfo: [NSURLErrorFailingURLErrorKey: request.url as Any])
                    }
                    let data = try Data(contentsOf: file, options: .mappedIfSafe)
                    try Task.checkCancellation()
                    let mimeType = Self.mimeType(for: file)
                    let response = URLResponse(
                        url: url,
                        mimeType: mimeType,
                        expectedContentLength: data.count,
                        textEncodingName: mimeType.hasPrefix("text/") ? "utf-8" : nil
                    )
                    continuation.yield(.response(response))
                    continuation.yield(.data(data))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func fileURL(for url: URL) -> URL? {
        switch ContentURL.resource(for: url) {
        case .content(let path): bundleURL.appending(path: path)
        case .reader(let name): readerURL.appending(path: name)
        case nil: nil
        }
    }

    private static func mimeType(for file: URL) -> String {
        UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
    }
}
