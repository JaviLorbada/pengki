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
    /// The sheet's, for a worktree with more than one thing to lose.
    let removal = Removal<WorktreeQuestion>()
    /// What the alert asks about, for any other; nil while it is closed.
    private(set) var alert: WorktreeQuestion?
    /// The name of the worktree going since the alert closed; nil otherwise.
    private(set) var removing: String?
    /// What went wrong with the last removal the alert asked about.
    private(set) var problem: String?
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
            ?? self.worktrees.first { $0.wouldLose == nil }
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
        worktree.wouldLose.map { "\($0), so it stays." } ?? self.removalBlock
    }

    /// Selects `worktree` and asks before removing it.
    func askToRemove(_ worktree: GitWorktree) {
        guard self.removalBlock == nil else {
            return
        }

        self.select(worktree)
        self.problem = nil
        self.ask(WorktreeQuestion(worktree: worktree, loss: WorktreeLoss()))
    }

    private func ask(_ question: WorktreeQuestion) {
        if question.isBrief {
            self.alert = question
        } else {
            self.removal.ask(question)
        }
    }

    func dismissAlert() {
        self.alert = nil
    }

    /// Removes the worktree the alert asked about, which has closed: what
    /// goes wrong is said above the list. One that got another disk since
    /// stays, and an alert says so instead.
    func confirm(_ asked: WorktreeQuestion) async {
        if let block = self.removalBlock {
            self.problem = String(localized: block)
            return
        }

        self.removing = asked.worktree.name
        defer { self.removing = nil }
        switch await self.scan.removeWorktree(asked.worktree, accepting: asked.loss) {
        case .removed,
             .trashed:
            self.selectedPath = nil
        case let .holdsMore(loss) where loss.mountedDisks != []:
            self.ask(WorktreeQuestion(worktree: asked.worktree, loss: loss, isAgain: true))
        case .holdsMore,
             .kept,
             .failed:
            self.problem = asked.failure
        }
    }

    /// Removes the worktree the sheet asks about, and closes it.
    func remove(_ asked: WorktreeQuestion) async {
        guard self.removalBlock == nil else {
            return
        }

        if await self.removal.run(asked, failure: asked.failure, remove: self.isRemoved) {
            self.selectedPath = nil
        }
    }

    private func isRemoved(_ asked: WorktreeQuestion) async -> Bool {
        await self.scan.removeWorktree(asked.worktree, accepting: asked.loss) == .removed
    }

    /// The git command that removes `worktree`, to run in Terminal.
    func removalCommand(for worktree: GitWorktree) -> String {
        self.scan.policy.map { worktree.removalCommand(policy: $0) } ?? ""
    }

    var subtitle: String {
        StatusText.worktrees(self.scan.extras?.worktrees, isLoading: self.scan.isLoadingWorktrees)
    }
}
