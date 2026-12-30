import Foundation
import Observation
import PengkiKit

/// The worktrees screen's own state: the worktree selected, the removal
/// sheet, what the screen says under its title, and Reveal in Finder.
@MainActor
@Observable
final class WorktreesViewModel {
    /// The worktree selected, by its path.
    private(set) var selectedPath: String?
    let removal = Removal<GitWorktree>()
    private let scan: any Listings
    private let preferences: Preferences
    private let finder: any FileRevealing

    init(scan: any Listings, preferences: Preferences, finder: any FileRevealing) {
        self.scan = scan
        self.preferences = preferences
        self.finder = finder
    }

    var worktrees: [GitWorktree] {
        self.scan.extras?.worktrees ?? []
    }

    /// Days without a commit before a worktree is flagged.
    var staleDays: Int {
        self.preferences.staleDays
    }

    /// The selected worktree, or the first with nothing to lose, or the first.
    var current: GitWorktree? {
        self.worktrees.first { $0.path == self.selectedPath }
            ?? self.worktrees.first { $0.keptBecause == nil }
            ?? self.worktrees.first
    }

    func select(_ worktree: GitWorktree) {
        self.selectedPath = worktree.path
    }

    /// Selects the worktree above or below the one shown, as an arrow key
    /// does, and gives its path, for the list to scroll to.
    func select(_ move: RowMove) -> String? {
        guard let worktree = move.row(in: self.worktrees, from: self.current?.id) else {
            return nil
        }

        self.select(worktree)
        return worktree.id
    }

    /// The inspector's Reveal in Finder.
    func reveal(_ worktree: GitWorktree) {
        self.finder.reveal(worktree.path)
    }

    /// Why no worktree can be removed right now, or nil when one can.
    var removalBlock: LocalizedStringResource? {
        self.scan.removalBlock
    }

    /// Why `worktree` can't be removed, or nil when it can.
    func removalBlock(for worktree: GitWorktree) -> LocalizedStringResource? {
        worktree.keptBecause.map { "\($0), so it stays." } ?? self.removalBlock
    }

    /// Selects `worktree` and opens the removal sheet for it.
    func askToRemove(_ worktree: GitWorktree) {
        guard self.removalBlock == nil else {
            return
        }

        self.select(worktree)
        self.removal.ask(worktree)
    }

    /// Removes the worktree on the sheet with git, then lists worktrees again.
    /// One that got another disk since stays, and the sheet says so instead.
    func remove(_ worktree: GitWorktree) async {
        guard self.removalBlock == nil else {
            return
        }

        var removal = WorktreeRemoval.failed
        await self.removal.run(
            worktree,
            failure: "Git didn't remove it. It may have changed since it was listed, or hold a submodule; run the "
                + "command in Terminal to see why.",
        ) { worktree in
            removal = await self.scan.removeWorktree(worktree, accepting: WorktreeLoss())
            if case let .holdsMore(loss) = removal {
                return loss.mountedDisks != []
            }
            return removal.isGone
        }
        switch removal {
        case .removed,
             .trashed:
            self.selectedPath = nil
        case let .holdsMore(loss) where loss.mountedDisks != []:
            self.removal.ask(worktree.replacing(mountedDisks: loss.mountedDisks))
        case .holdsMore,
             .kept,
             .failed:
            break
        }
    }

    /// The git command that removes `worktree`, to run in Terminal.
    func removalCommand(for worktree: GitWorktree) -> String {
        self.scan.policy.map { worktree.removalCommand(policy: $0) } ?? ""
    }

    var subtitle: String {
        StatusText.worktrees(self.scan.extras?.worktrees, isLoading: self.scan.isLoadingWorktrees)
    }
}
