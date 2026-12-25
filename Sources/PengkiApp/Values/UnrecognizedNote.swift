import PengkiKit

/// What a clean's question says of the folders Xcode didn't make that it
/// takes: each by name, that they go to the Trash and don't come back by
/// building, and which are or hold a git repository.
struct UnrecognizedNote {
    let folders: [CheckedFolder]
    /// The most a sentence names, so the alert fits the screen.
    private let most = 8

    /// "Notes" for one, "3 folders" for more.
    var subject: String {
        self.folders.count == 1 ? self.folders[0].name : "\(self.folders.count) folders"
    }

    /// - Parameter othersAreDeleted: the rest of the clean is deleted for
    ///   good, so it says these still go to the Trash.
    func text(othersAreDeleted: Bool) -> String {
        let one = self.folders.count == 1
        let go = switch (one, othersAreDeleted) {
        case (true, false):
            "goes"
        case (true, true):
            "still goes"
        case (false, false):
            "go"
        case (false, true):
            "still go"
        }
        return [
            "\(self.names(self.folders)) \(go) to the Trash, so \(one ? "it" : "they") can be put back.",
            "Xcode didn't make \(one ? "it" : "them"), and building doesn't bring \(one ? "it" : "them") back.",
            self.repositories,
            self.unchecked,
        ]
        .filter { !$0.isEmpty }
        .joined(separator: " ")
    }

    /// "Atlas is a git repository. Work holds one, client/api. Their edits
    /// and commits go too."; empty without any.
    private var repositories: String {
        let are = self.folders.filter(\.isRepository)
        let hold = self.folders.filter { !$0.isRepository && !$0.repositoriesInside.isEmpty }
        var sentences: [String] = []
        if !are.isEmpty {
            sentences.append("\(self.names(are)) \(are.count == 1 ? "is a git repository" : "are git repositories").")
        }
        if hold.count == 1 {
            sentences.append("\(hold[0].name) holds a git repository, \(hold[0].repositoriesInside[0]).")
        } else if hold.count > 1 {
            sentences.append("\(self.names(hold)) each hold a git repository.")
        }
        guard !sentences.isEmpty else {
            return ""
        }

        sentences.append("\(are.count + hold.count == 1 ? "Its" : "Their") edits and commits go too.")
        return sentences.joined(separator: " ")
    }

    private var unchecked: String {
        let unknown = self.folders.filter { $0.repository == .unknown }
        return unknown.isEmpty ? "" : "Pengki couldn't check all of \(self.names(unknown)) for git repositories."
    }

    /// "A, B and C"; past the most, "A, B, ... and 4 more".
    private func names(_ folders: [CheckedFolder]) -> String {
        guard folders.count > self.most else {
            return CleanPrompt.names(folders.map(\.name))
        }

        let shown = folders.prefix(self.most - 1).map(\.name)
        return CleanPrompt.names(shown + ["\(folders.count - shown.count) more"])
    }
}
