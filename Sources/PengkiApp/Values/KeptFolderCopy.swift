import PengkiKit

/// The words the window uses for a folder the scan kept.
extension KeptFolder {
    /// Why it was kept, after its name: "holds a git repository, chart-kit".
    /// For one with clones of packages, whose commits are in it and where each
    /// worktree is: "has the commits of a git worktree, ~/Fix".
    /// - Parameters:
    ///   - plural: whether its name takes "have" rather than "has".
    ///   - tilde: writes a path with a `~` for the home.
    func keptBecause(plural: Bool = false, tilde: (String) -> String) -> String {
        guard let worktrees else {
            return self.repositoryInside.map { "holds a git repository, \($0)" } ?? "is a git repository"
        }

        let names = CleanPrompt.names(worktrees.map(tilde))
        let has = plural ? "have" : "has"
        let more = self.unread == nil
            ? ""
            : ", and may have more, since \(plural ? "they" : "it") couldn't be read whole"
        return switch worktrees.count {
        case 0:
            "couldn't be read whole, and may have a git worktree's commits"
        case 1:
            "\(has) the commits of a git worktree, \(names)\(more)"
        default:
            "\(has) the commits of \(worktrees.count) git worktrees, \(names)\(more)"
        }
    }

    /// Why it was kept, on a line of its own: "Holds a git repository, chart-kit".
    func reason(tilde: (String) -> String) -> String {
        let because = self.keptBecause(tilde: tilde)
        return because.prefix(1).uppercased() + because.dropFirst()
    }
}

extension ItemResult {
    /// Whether it is one cache of package clones, which goes by the item's
    /// name. Where there are several, each one's place tells them apart.
    var isOnePackageCache: Bool {
        [.swiftpmCache, .sourcePackages].contains(self.item) && self.paths.count == 1
    }

    /// What a sentence about `folder`, one it kept, starts with, and whether
    /// that takes "have" rather than "has": "Ledger/.build", "DerivedData for
    /// Kite", "The SwiftPM cache", or what a clean takes it with, "The rest of
    /// DerivedData".
    func subject(of folder: KeptFolder) -> (text: String, plural: Bool) {
        let name = self.listed(.folder(folder.path)).sentenceName(in: self)
        return (CleanPrompt.capitalized(name), self.isOnePackageCache && self.item == .sourcePackages)
    }
}
