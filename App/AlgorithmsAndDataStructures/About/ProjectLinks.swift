import Foundation

/// Where the app sends people for credits, problems and source. Everything else the app shows is offline.
enum ProjectLinks {
    static let repository = URL(string: "https://github.com/patgarner/algorithms-and-data-structures")!
    /// Corrections land in this repo's overlay, not upstream, so content problems are reported here.
    static let reportProblem = URL(string: "https://github.com/patgarner/algorithms-and-data-structures/issues/new")!
    static let swiftAlgorithmClub = URL(string: "https://github.com/kodecocodes/swift-algorithm-club")!
    static let swiftAlgorithmClubContributors = URL(string: "https://github.com/kodecocodes/swift-algorithm-club/graphs/contributors")!
}

/// Version and licence for the app itself, from its Info.plist and resources.
enum AppInfo {
    static var version: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let short = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        return "Version \(short) (\(build))"
    }

    /// The repo's LICENSE, which the Build Content phase copies in as LICENSE.txt.
    static var licenseURL: URL? {
        Bundle.main.url(forResource: "LICENSE", withExtension: "txt")
    }
}
