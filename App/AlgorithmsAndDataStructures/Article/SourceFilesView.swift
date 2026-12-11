import ContentKit
import SwiftUI

/// Where a `code://<id>/<path>` link goes: the Swift files at `path` in the topic, as plain text.
///
/// A stopgap so article code links work offline now. The Code view (#16) replaces it with
/// highlighting, copy and share.
struct SourceFilesView: View {
    let library: ContentLibrary
    let topicID: Topic.ID
    let path: String

    var body: some View {
        let files = sourceFiles
        Group {
            if files.isEmpty {
                ContentUnavailableView("No Source Files", systemImage: "swift", description: Text(path))
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        ForEach(files, id: \.self) { file in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(displayName(file))
                                    .font(.headline)
                                Text(contents(of: file))
                                    .font(.system(.callout, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationTitle(title)
    }

    private var topicFolder: String { "\(topicID)/" }

    /// Bundle paths of the topic's Swift files under `path`: one file, or every file in a folder.
    private var sourceFiles: [String] {
        let code = library.files(for: topicID)?.code ?? []
        let target = topicFolder + path
        return code.filter { path.isEmpty || $0 == target || $0.hasPrefix(target + "/") }
    }

    private var title: String {
        path.isEmpty ? (library.topic(id: topicID)?.title ?? "Code") : (path as NSString).lastPathComponent
    }

    private func displayName(_ file: String) -> String {
        file.hasPrefix(topicFolder) ? String(file.dropFirst(topicFolder.count)) : file
    }

    private func contents(of file: String) -> String {
        (try? String(contentsOf: library.bundleURL.appending(path: file), encoding: .utf8)) ?? "Couldn't read \(file)."
    }
}
