import PengkiKit
@testable import PengkiApp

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
    var isScanTaskRunning = false
    var policy: PathPolicy?
    var removes = true
    /// The disks a worktree turns out to hold when it is removed.
    var mountedDisks: [String]? = []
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

    func removeWorktree(_ worktree: GitWorktree) async -> WorktreeRemoval {
        self.askedToRemove.append(worktree.path)
        guard self.mountedDisks == [] else {
            return .holdsMore(WorktreeLoss(mountedDisks: self.mountedDisks))
        }
        guard self.removes else {
            return .failed
        }

        self.extras?.worktrees.removeAll { $0.path == worktree.path }
        return .removed
    }
}
