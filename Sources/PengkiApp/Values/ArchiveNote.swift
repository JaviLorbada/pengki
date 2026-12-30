import PengkiKit

/// What a clean's question says of the folders it takes that hold an Xcode
/// archive, which go to the Trash whatever happens to the others: a line of
/// their own, and which archives no build brings back.
struct ArchiveNote {
    /// "Atlas/build", or "2 folders".
    let subject: String
    /// What those folders take.
    let kilobytes: Int64
    /// Whether the clean takes nothing else.
    let isAll: Bool
    /// Those folders, by name up to three.
    let line: CleanQuestionLine
    /// "Atlas/build holds an Xcode archive, App.xcarchive from 2026-10-19."
    let caution: String

    /// The folders among `parts` of `result`, in their order; nil when none
    /// holds one.
    init?(_ parts: [ItemPart], of result: ItemResult) {
        let holding = parts.filter(result.holdsArchive)
        guard let first = holding.first else {
            return nil
        }

        self.subject = holding.count == 1 ? first.sentenceName(in: result) : "\(holding.count) folders"
        self.kilobytes = holding.reduce(0) { $0 + result.kilobytes(of: $1) }
        self.isAll = holding.count == parts.count
        self.line = CleanQuestionLine(
            kind: .archived,
            names: holding.count <= 3 ? CleanPrompt.names(holding.map { $0.sentenceName(in: result) }) : self.subject,
            size: SizeText.of(kilobytes: self.kilobytes),
        )
        let archives = holding.flatMap(result.archives).map { archive in
            archive.name + (archive.created.map { " from \(DayFormat.utc($0))" } ?? "")
        }
        // The most a sentence names, so the sheet fits the screen.
        let most = 4
        let shown = archives.count > most
            ? archives.prefix(most - 1) + ["\(archives.count - most + 1) more"]
            : archives
        self.caution = "\(self.subject) \(holding.count == 1 ? "holds" : "hold") "
            + "\(archives.count == 1 ? "an Xcode archive" : "\(archives.count) Xcode archives"), "
            + "\(CleanPrompt.names(shown))."
    }
}
