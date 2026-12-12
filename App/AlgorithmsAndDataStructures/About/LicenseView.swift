import ContentKit
import SwiftUI

/// A licence file from the app or the content bundle, reflowed to fit the screen.
struct LicenseView: View {
    let title: String
    /// Nil when the file is missing. Read once: it's a few hundred bytes in the app bundle.
    private let blocks: [LicenseText.Block]?

    init(title: String, url: URL?) {
        self.title = title
        if let url, let text = try? String(contentsOf: url, encoding: .utf8) {
            blocks = LicenseText.blocks(text)
        } else {
            blocks = nil
        }
    }

    var body: some View {
        Group {
            if let blocks {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(blocks.indices, id: \.self) { index in
                            switch blocks[index] {
                            case .paragraph(let text): Text(text)
                            case .rule: Divider()
                            }
                        }
                    }
                    .textSelection(.enabled)
                    .frame(maxWidth: 700, alignment: .leading)
                    .padding()
                    .frame(maxWidth: .infinity)
                }
            } else {
                // Both files are copied in at build time, so this means a broken build.
                ContentUnavailableView("Licence Missing", systemImage: "doc.questionmark")
            }
        }
        .navigationTitle(title)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }
}
