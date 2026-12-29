import Foundation

/// A status line cut to the room it has by whole sentences, the last first,
/// so each line is written with what matters most at its start.
struct StatusSentences {
    private let sentences: [String]

    init(_ text: String) {
        // A full stop inside a sentence, as in "3.3 GB in ~/.gradle", has no
        // space after it.
        let parts = text.components(separatedBy: ". ")
        self.sentences = parts.enumerated().map { index, part in
            index < parts.count - 1 ? "\(part)." : part
        }
    }

    /// All of it, then without its last sentence, and so on down to the first
    /// alone.
    var shorter: [String] {
        (1...self.sentences.count).reversed().map { self.sentences.prefix($0).joined(separator: " ") }
    }
}
