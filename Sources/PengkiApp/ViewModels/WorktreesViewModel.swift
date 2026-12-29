import Foundation
import Observation
import PengkiKit

/// The worktrees screen's own state: the worktree selected, the question
/// before one goes, those moved to the Trash and Put Back, what the screen says
/// under its title, and Reveal in Finder.
@MainActor
@Observable
final class WorktreesViewModel {
    /// The worktree selected, by its path.
    private(set) var selectedPath: String?
    /// The project chosen in the header, by its repository's path.
    private var chosenProject: String?
    /// The sheet's, for a worktree with more than one thing to lose.
    let removal = Removal<WorktreeQuestion>()
    /// What the alert asks about, for any other; nil while it is closed.
    private(set) var alert: WorktreeQuestion?
    /// The name of the worktree going since the alert closed; nil otherwise.
    private(set) var removing: String?
    /// The worktrees moved to the Trash since the app opened.
    private(set) var trashed: [TrashedWorktree] = []
    /// What went wrong with looking at a worktree, with the last removal the
    /// alert asked about, or with Put Back.
    private(set) var problem: String?
    /// Counts the times a question was asked for, so an answer that comes
    /// after a newer one was is dropped.
    private var requests = 0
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

    /// The worktrees by project, with the one chosen.
    var projects: WorktreeProjects {
        WorktreeProjects(self.worktrees, chosen: self.chosenProject)
    }

    /// The only project the list shows, by its repository's path; nil for all,
    /// also once the one chosen has no worktrees left. The header's menu sets it.
    var project: String? {
        get { self.projects.chosen?.path }
        set { self.chosenProject = newValue }
    }

    /// Days without a commit before a worktree is flagged.
    var staleDays: Int {
        self.preferences.staleDays
    }

    /// The selected worktree while the list shows it, or the first with
    /// nothing to lose, or the first.
    var current: GitWorktree? {
        let rows = self.projects.rows
        return rows.first { $0.path == self.selectedPath }
            ?? rows.first { $0.wouldLose == nil }
            ?? rows.first
    }

    /// Selects `worktree`, showing every project if the one chosen hides it.
    func select(_ worktree: GitWorktree) {
        self.selectedPath = worktree.path
        if worktree.repository != self.project {
            self.project = nil
        }
    }

    /// Selects the worktree above or below the one shown, as an arrow key
    /// does, and gives its path, for the list to scroll to.
    func select(_ move: RowMove) -> String? {
        guard let worktree = move.row(in: self.projects.rows, from: self.current?.id) else {
            return nil
        }

        self.select(worktree)
        return worktree.id
    }

    /// The inspector's Reveal in Finder.
    func reveal(_ worktree: GitWorktree) {
        self.finder.reveal(worktree.path)
    }

    /// Why no worktree can be removed or put back right now, or nil when one can.
    var removalBlock: LocalizedStringResource? {
        self.scan.removalBlock
    }

    /// Selects `worktree`, looks at what removing it would lose, and asks. When
    /// that can't be told, it says so instead: no answer isn't nothing to lose.
    func askToRemove(_ worktree: GitWorktree) async {
        guard self.removalBlock == nil else {
            return
        }

        self.select(worktree)
        self.problem = nil
        self.requests += 1
        let request = self.requests
        let loss = await self.scan.loss(of: worktree)
        guard request == self.requests else {
            return
        }
        guard let loss else {
            self.problem = "Couldn't check what \(worktree.title) holds, so it stays. Scan again, in case it changed "
                + "since it was listed."
            return
        }

        self.ask(WorktreeQuestion(worktree: worktree, loss: loss))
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
    /// goes wrong is said above the list. One that holds more than the alert
    /// said stays, and is asked about again.
    func confirm(_ asked: WorktreeQuestion) async {
        if let block = self.removalBlock {
            self.problem = String(localized: block)
            return
        }

        self.removing = asked.worktree.title
        defer { self.removing = nil }
        switch await self.scan.removeWorktree(asked.worktree, accepting: asked.loss) {
        case let .holdsMore(loss):
            self.ask(WorktreeQuestion(worktree: asked.worktree, loss: loss, isAgain: true))
        case let .kept(warning):
            self.problem = warning
        case .failed:
            self.problem = asked.failure
        case let gone:
            self.took(gone)
        }
    }

    /// Removes the worktree the sheet asks about, and closes it. One that
    /// holds more than the sheet said stays, and the sheet asks again.
    func remove(_ asked: WorktreeQuestion) async {
        guard self.removalBlock == nil else {
            return
        }

        var removal = WorktreeRemoval.failed
        await self.removal.run(asked, failure: asked.failure) { asked in
            removal = await self.scan.removeWorktree(asked.worktree, accepting: asked.loss)
            return removal != .failed
        }
        if case let .holdsMore(loss) = removal {
            self.removal.ask(WorktreeQuestion(worktree: asked.worktree, loss: loss, isAgain: true))
        } else if case let .kept(warning) = removal {
            self.problem = warning
        } else if removal.isGone {
            self.took(removal)
        }
    }

    private func took(_ removal: WorktreeRemoval) {
        self.selectedPath = nil
        if case let .trashed(worktree) = removal {
            self.trashed.append(worktree)
        }
    }

    /// "Moved try-cache to the Trash, 43 MB."; nil when none went.
    var trashedText: String? {
        guard !self.trashed.isEmpty else {
            return nil
        }

        let size = SizeText.of(kilobytes: self.trashed.reduce(0) { $0 + $1.worktree.kilobytes })
        let what = self.trashed.count == 1 ? self.trashed[0].worktree.title : "\(self.trashed.count) worktrees"
        return "Moved \(what) to the Trash, \(size)."
    }

    /// Puts back every worktree moved to the Trash since the app opened. One
    /// that didn't come can be tried again, unless it surely left the Trash.
    func putBack() async {
        if let block = self.removalBlock {
            self.problem = String(localized: block)
            return
        }

        let worktrees = self.trashed
        let returns = await self.scan.putBack(worktrees)
        self.trashed = zip(worktrees, returns).filter { [.failed, .replaced].contains($0.1) }.map(\.0)
        self.problem = WorktreeReturnNote(worktrees, returns).text
    }

    /// The git command that removes `worktree`, to run in Terminal.
    func removalCommand(for worktree: GitWorktree) -> String {
        self.scan.policy.map { worktree.removalCommand(policy: $0) } ?? ""
    }

    /// What the screen says under its title: of the project chosen alone, whose
    /// name the header's menu shows.
    var subtitle: String {
        StatusText.worktrees(self.scan.extras.map { _ in self.projects.rows }, isLoading: self.scan.isLoadingWorktrees)
    }
}
