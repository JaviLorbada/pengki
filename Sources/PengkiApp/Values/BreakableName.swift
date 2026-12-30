/// A name that can go on to another line where its parts meet: after a hyphen,
/// an underscore, a slash or a dot, and before a capital, as in
/// "CustomerPortal". Text breaks at spaces by itself, and a long word without
/// any wherever the line ends, in the middle of a part.
struct BreakableName {
    /// The name with a zero-width space at each place it can break: only to be
    /// drawn, never to be read out, copied or compared.
    let text: String

    init(_ name: String) {
        self.text = name
            .split(separator: " ", omittingEmptySubsequences: false)
            // A shorter word fits on any row's line, so it stays whole: "GitHub".
            .map { $0.count > 20 ? $0.breakingWhereItsPartsMeet : String($0) }
            .joined(separator: " ")
            // A count stays with the word before it: "checkouts (1)".
            .replacing(/\ (?=\(\d+\)$)/, with: "\u{A0}")
    }
}

extension Substring {
    fileprivate var breakingWhereItsPartsMeet: String {
        zip(self, self.dropFirst()).reduce(into: String(self.prefix(1))) { text, pair in
            if self.partsMeet(between: pair.0, and: pair.1) {
                text.append("\u{200B}")
            }
            text.append(pair.1)
        }
    }

    private func partsMeet(between before: Character, and after: Character) -> Bool {
        switch before {
        case "-",
             "_",
             "/":
            true
        case ".":
            // Not inside a version, such as 27.1.
            !after.isNumber
        default:
            before.isLowercase && after.isUppercase
        }
    }
}
