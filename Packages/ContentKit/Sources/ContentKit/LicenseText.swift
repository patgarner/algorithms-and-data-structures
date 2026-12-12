import Foundation

/// A licence file as paragraphs to show on screen.
///
/// Licence files are hard-wrapped at about 78 columns, which reads as ragged text in a narrow
/// column. This joins each paragraph's lines so the text view wraps them itself. Only lines that
/// were wrapped (nearly full width) are joined; short lines, such as one copyright line after
/// another, keep their breaks.
public enum LicenseText {
    /// A line at least this long was wrapped by the author's editor, not ended on purpose.
    static let wrappedLineLength = 60

    public enum Block: Hashable, Sendable {
        case paragraph(String)
        /// A line of only dashes, as the app's LICENSE uses before its note on bundled content.
        case rule
    }

    public static func blocks(_ text: String) -> [Block] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        return lines.split { $0.trimmingCharacters(in: .whitespaces).isEmpty }.map { paragraph in
            var joined = ""
            var previousLength = 0
            for line in paragraph {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if !joined.isEmpty {
                    joined += previousLength >= wrappedLineLength ? " " : "\n"
                }
                joined += trimmed
                previousLength = trimmed.count
            }
            return !joined.isEmpty && joined.allSatisfy { $0 == "-" } ? .rule : .paragraph(joined)
        }
    }
}
