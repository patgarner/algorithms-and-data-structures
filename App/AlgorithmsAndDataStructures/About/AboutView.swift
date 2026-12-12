import ContentKit
import SwiftUI

/// Screens pushed from About.
enum AboutRoute: Hashable {
    case authors
    case license(LicenseDocument)
}

/// A licence the About screen can show.
enum LicenseDocument: Hashable {
    case app
    case swiftAlgorithmClub
}

/// About, credits and how to report problems (#19).
///
/// On iPhone and iPad this is a sidebar item, shown like Home. On the Mac it's the window that the
/// app menu's About item opens: AppKit's `orderFrontStandardAboutPanel(_:)` only takes a credits
/// string, and these credits need navigation and links, so the app replaces it with its own `Window`.
///
/// Pushes `AboutRoute` and, from the authors list, `TopicRoute`. The enclosing stack must register
/// `TopicRoute`; this view registers `AboutRoute` itself.
struct AboutView: View {
    let library: ContentLibrary

    var body: some View {
        Form {
            Section {
                header
            }

            Section {
                CreditRow(title: "Original App", detail: "Alexander Murphy, 2020")
                CreditRow(title: "Revival", detail: "Pat Garner, 2026")
                CreditRow(
                    title: "Articles and Code",
                    detail: "The Swift Algorithm Club, created by Matthijs Hollemans and written by its contributors."
                )
                NavigationLink(value: AboutRoute.authors) {
                    LabeledContent("Article Authors", value: library.topicCredits.count, format: .number)
                }
                Link(destination: ProjectLinks.swiftAlgorithmClub) {
                    Label("Swift Algorithm Club on GitHub", systemImage: "arrow.up.right.square")
                }
            } header: {
                Text("Credits")
            } footer: {
                Text("This app isn't affiliated with or endorsed by Kodeco.")
            }

            Section {
                Text("Found a mistake in an article or its code? This app keeps its own corrections, so report it here rather than to the Swift Algorithm Club.")
                Link(destination: ProjectLinks.reportProblem) {
                    Label("Report a Content Problem", systemImage: "exclamationmark.bubble")
                }
                Link(destination: ProjectLinks.repository) {
                    Label("Source Code", systemImage: "chevron.left.forwardslash.chevron.right")
                }
            } header: {
                Text("Report a Problem")
            }

            Section {
                NavigationLink(value: AboutRoute.license(.app)) {
                    LabeledContent("Algorithms & Data Structures", value: "MIT")
                }
                NavigationLink(value: AboutRoute.license(.swiftAlgorithmClub)) {
                    LabeledContent("Swift Algorithm Club", value: "MIT")
                }
            } header: {
                Text("Licences")
            } footer: {
                if let commit = library.manifest.upstream.commit {
                    Text("Articles, images and Swift sources are from the Swift Algorithm Club at commit \(commit.prefix(7)).")
                }
            }
        }
        .formStyle(.grouped)
        .navigationTitle("About")
        .navigationDestination(for: AboutRoute.self) { route in
            switch route {
            case .authors:
                AuthorsView(credits: library.topicCredits, uncreditedCount: library.uncreditedTopicCount)
            case .license(.app):
                LicenseView(title: "Algorithms & Data Structures", url: AppInfo.licenseURL)
            case .license(.swiftAlgorithmClub):
                LicenseView(title: "Swift Algorithm Club", url: library.upstreamLicenseURL)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Algorithms & Data Structures")
                .font(.title2.bold())
            Text(AppInfo.version)
                .foregroundStyle(.secondary)
            Text("Swift Algorithm Club articles with their Swift implementations, all available offline. Free and open source.")
                .padding(.top, 4)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct CreditRow: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
