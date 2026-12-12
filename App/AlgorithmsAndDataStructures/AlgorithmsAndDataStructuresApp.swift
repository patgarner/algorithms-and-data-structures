import ContentKit
import SwiftUI

@main
struct AlgorithmsAndDataStructuresApp: App {
    /// Loaded once at launch. Everything the app reads ships in Content.bundle, so there's no
    /// network and nothing to wait for; a failure here means a broken build, and it's shown, not hidden.
    @State private var content = Result { try ContentLibrary.bundled() }

    var body: some Scene {
        WindowGroup {
            loaded { library in
                BrowserView(library: library)
            }
        }
        #if os(macOS)
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .appInfo) {
                AboutCommand()
            }
            // Replaces "Help isn't available": the app has no Help Book.
            CommandGroup(replacing: .help) {
                HelpCommands()
            }
        }
        #endif

        #if os(macOS)
        // The app menu's About item opens this instead of the standard About panel (see AboutView).
        Window("About Algorithms & Data Structures", id: AboutCommand.windowID) {
            loaded { library in
                AboutWindow(library: library)
            }
            .frame(minWidth: 420, minHeight: 480)
            .windowMinimizeBehavior(.disabled)
        }
        .defaultSize(width: 520, height: 680)
        .restorationBehavior(.disabled)
        #endif
    }

    @ViewBuilder
    private func loaded(@ViewBuilder _ content: (ContentLibrary) -> some View) -> some View {
        switch self.content {
        case .success(let library):
            content(library)
        case .failure(let error):
            ContentUnavailableView(
                "Content Couldn't Load",
                systemImage: "exclamationmark.triangle",
                description: Text(error.localizedDescription)
            )
        }
    }
}

#if os(macOS)
/// The About window's own stack. An article opened from Article Authors can link to others, and
/// those push here too, so Back works as it does in the main window.
private struct AboutWindow: View {
    let library: ContentLibrary

    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            AboutView(library: library)
                .navigationDestination(for: TopicRoute.self) { route in
                    TopicRouteDestination(library: library, route: route) { link in
                        if let next = TopicRoute(link, in: library) { path.append(next) }
                    }
                }
        }
    }
}

private struct AboutCommand: View {
    static let windowID = "about"

    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("About Algorithms & Data Structures") {
            openWindow(id: Self.windowID)
        }
    }
}

private struct HelpCommands: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button("Report a Content Problem…") {
            openURL(ProjectLinks.reportProblem)
        }
        Button("Algorithms & Data Structures on GitHub") {
            openURL(ProjectLinks.repository)
        }
        Button("Swift Algorithm Club on GitHub") {
            openURL(ProjectLinks.swiftAlgorithmClub)
        }
    }
}
#endif
