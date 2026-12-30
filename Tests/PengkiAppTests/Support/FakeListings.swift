@testable import PengkiApp
@testable import PengkiKit

/// What a scan listed, as a test sets it. simctl and git remove what they
/// are asked to unless `removes` is false; either way, what was asked is kept,
/// a simulator's with its action.
@MainActor
final class FakeListings: Listings {
    var extras: Extras?
    var android: AndroidReport?
    var isLoadingExtras = false
    var isLoadingWorktrees = false
    var isLoadingAndroid = false
    var agents: [AgentTool]?
    var isLoadingAgents = false
    var isRemovingListing = false
    var isScanTaskRunning = false
    var isCleaning = false
    var policy: PathPolicy?
    var removes = true
    /// What each worktree would lose, by its path; nothing if not here.
    var losses: [String: WorktreeLoss] = [:]
    /// Whether git can say what a worktree holds.
    var canLook = true
    /// What happens before it answers.
    var whileLooking: (GitWorktree) async -> Void = { _ in }
    /// Set when another folder takes a worktree's place as it goes.
    var keptWarning: String?
    /// What becomes of each worktree put back.
    var putsBack = WorktreeReturn.back
    private(set) var askedToRemove: [String] = []

    init(extras: Extras? = nil, android: AndroidReport? = nil) {
        self.extras = extras
        self.android = android
    }

    func removeRuntime(_ runtime: SimulatorRuntime) async -> Bool {
        self.askedToRemove.append(runtime.id)
        if self.removes {
            self.extras?.runtimes.removeAll { $0.id == runtime.id }
        }
        return self.removes
    }

    func perform(_ action: Simulator.Action, on simulators: [Simulator]) async -> Bool {
        self.askedToRemove += simulators.map { "\(action.rawValue) \($0.id)" }
        if self.removes, action == .delete, let extras = self.extras {
            self.extras = Extras(
                xcodes: extras.xcodes,
                runtimes: extras.runtimes,
                worktrees: extras.worktrees,
                simulators: extras.simulators.filter { !simulators.contains($0) },
            )
        }
        return self.removes
    }

    func loss(of worktree: GitWorktree) async -> WorktreeLoss? {
        await self.whileLooking(worktree)
        return self.canLook ? self.losses[worktree.path] ?? WorktreeLoss() : nil
    }

    /// As the kit does: again first, then git's way or the Trash.
    func removeWorktree(_ worktree: GitWorktree, accepting accepted: WorktreeLoss) async -> WorktreeRemoval {
        let loss = self.losses[worktree.path] ?? WorktreeLoss()
        guard loss.isCovered(by: accepted) else {
            return .holdsMore(loss)
        }

        self.askedToRemove.append(worktree.path)
        if let keptWarning {
            return .kept(warning: keptWarning)
        }
        guard self.removes else {
            return .failed
        }

        self.extras?.worktrees.removeAll { $0.path == worktree.path }
        guard !loss.isNothing else {
            return .removed
        }

        return .trashed(TrashedWorktree(
            worktree: worktree,
            keptBranch: nil,
            folder: CleanOutcome.Removed(original: worktree.path, trashed: "/Trash/\(worktree.name)"),
            branch: worktree.branch,
            lock: loss.lock,
        ))
    }

    func putBack(_ worktrees: [TrashedWorktree]) async -> [WorktreeReturn] {
        if [.back, .incomplete, .forgotten].contains(self.putsBack) {
            self.extras?.worktrees += worktrees.map(\.worktree)
        }
        return worktrees.map { _ in self.putsBack }
    }
}
