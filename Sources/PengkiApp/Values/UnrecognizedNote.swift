import PengkiKit

/// What a clean's question says of the folders Xcode didn't make: each it
/// takes by name, that they go to the Trash and don't come back by building,
/// and which are or hold a git repository; which stay all the same, and
/// which were gone already.
struct UnrecognizedNote {
    /// Those the clean takes.
    private let folders: [CheckedFolder]
    private let staying: [CheckedFolder]
    private let gone: [CheckedFolder]
    /// The most a sentence names, so the alert fits the screen.
    private let most = 8

    init(folders: [CheckedFolder]) {
        self.folders = folders.filter { !$0.stays }
        self.staying = folders.filter { $0.stays && !$0.isGone }
        self.gone = folders.filter(\.isGone)
    }

    /// "Notes" for one the clean takes, "3 folders" for more; nil for none.
    var subject: String? {
        self.folders.isEmpty ? nil : self.folders.count == 1 ? self.folders[0].name : "\(self.folders.count) folders"
    }

    /// - Parameter othersAreDeleted: the rest of the clean is deleted for
    ///   good, so it says these still go to the Trash.
    func text(othersAreDeleted: Bool) -> String {
        [self.going(othersAreDeleted: othersAreDeleted), self.repositories, self.kept, self.missing]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private func going(othersAreDeleted: Bool) -> String {
        guard !self.folders.isEmpty else {
            return ""
        }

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
        let them = one ? "it" : "them"
        return "\(self.names(self.folders)) \(go) to the Trash, so \(one ? "it" : "they") can be put back. "
            + "Xcode didn't make \(them), and building doesn't bring \(them) back."
    }

    /// "Atlas is a git repository. Work holds 2 git repositories, api and
    /// web. Their edits and commits go too."; empty without any. Those
    /// inside count instead when they are more than a sentence names.
    private var repositories: String {
        let are = self.folders.filter(\.isRepository)
        let hold = self.folders.filter { !$0.repositoriesInside.isEmpty }
        let inside = hold.reduce(0) { $0 + $1.repositoriesInside.count }
        guard !are.isEmpty || !hold.isEmpty else {
            return ""
        }

        var sentences: [String] = []
        if !are.isEmpty {
            sentences.append("\(self.names(are)) \(are.count == 1 ? "is a git repository" : "are git repositories").")
        }
        if inside > self.most {
            sentences.append("\(self.names(hold)) \(hold.count == 1 ? "holds" : "hold") \(inside) git repositories.")
        } else {
            sentences += hold.map(self.holding)
        }
        sentences.append("\(are.count + inside == 1 ? "Its" : "Their") edits and commits go too.")
        return sentences.joined(separator: " ")
    }

    /// "Work holds 2 git repositories, api and web."
    private func holding(_ folder: CheckedFolder) -> String {
        let inside = folder.repositoriesInside
        let many = inside.count == 1 ? "a git repository" : "\(inside.count) git repositories"
        return "\(folder.name) \(folder.isRepository ? "also " : "")holds \(many), \(CleanPrompt.names(inside))."
    }

    /// "Locked stays, since Pengki can't read all of it."; empty when all go.
    private var kept: String {
        switch self.staying.count {
        case 0:
            ""
        case 1:
            "\(self.staying[0].name) stays, since Pengki can't read all of it."
        default:
            "\(self.names(self.staying)) stay, since Pengki can't read all of them."
        }
    }

    /// "Old is already gone."; empty when none is.
    private var missing: String {
        self.gone.isEmpty ? "" : "\(self.names(self.gone)) \(self.gone.count == 1 ? "is" : "are") already gone."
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
