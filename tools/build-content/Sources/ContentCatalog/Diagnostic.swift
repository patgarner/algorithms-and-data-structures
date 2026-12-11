/// A problem found while building the outline. Any `.error` fails the build.
public struct Diagnostic: Equatable, Sendable, CustomStringConvertible {
    public enum Severity: String, Sendable {
        case error, warning, note
    }

    public var severity: Severity
    public var message: String

    public init(_ severity: Severity, _ message: String) {
        self.severity = severity
        self.message = message
    }

    public static func error(_ message: String) -> Diagnostic { Diagnostic(.error, message) }
    public static func warning(_ message: String) -> Diagnostic { Diagnostic(.warning, message) }
    public static func note(_ message: String) -> Diagnostic { Diagnostic(.note, message) }

    public var description: String { "\(severity.rawValue): \(message)" }
}

extension Array where Element == Diagnostic {
    public var hasErrors: Bool { contains { $0.severity == .error } }
}
