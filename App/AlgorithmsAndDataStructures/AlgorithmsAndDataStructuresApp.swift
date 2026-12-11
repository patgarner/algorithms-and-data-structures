import ContentKit
import SwiftUI

@main
struct AlgorithmsAndDataStructuresApp: App {
    /// Loaded once at launch. Everything the app reads ships in Content.bundle, so there's no
    /// network and nothing to wait for; a failure here means a broken build, and it's shown, not hidden.
    @State private var content = Result { try ContentLibrary.bundled() }

    var body: some Scene {
        WindowGroup {
            switch content {
            case .success(let library):
                BrowserView(library: library)
            case .failure(let error):
                ContentUnavailableView(
                    "Content Couldn't Load",
                    systemImage: "exclamationmark.triangle",
                    description: Text(error.localizedDescription)
                )
            }
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 720)
        #endif
    }
}
