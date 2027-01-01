import Foundation
import PengkiKit

/// What a scan lists besides the items: the Xcodes, runtimes, simulators and
/// worktrees, and what Android Studio and coding agents keep. Removing one, or deleting
/// or erasing simulators, lists them again.
///
/// `ScanModel` conforms. The Xcodes, runtimes, simulators, worktrees,
/// Android, agents and biggest things view models take it.
@MainActor
protocol Listings: AnyObject {
    /// Installed Xcodes, runtimes, simulators and worktrees.
    var extras: Extras? { get }
    /// What Android Studio keeps.
    var android: AndroidReport? { get }
    var isLoadingExtras: Bool { get }
    var isLoadingWorktrees: Bool { get }
    var isLoadingAndroid: Bool { get }
    /// What coding agents and AI tools keep, the largest first.
    var agents: [AgentTool]? { get }
    var isLoadingAgents: Bool { get }
    /// Whether a listing is being removed or put back, one at a time.
    var isRemovingListing: Bool { get }
    /// Whether a scan is still running, its listings included. Nothing
    /// listed can be removed until it ends.
    var isScanTaskRunning: Bool { get }
    /// Whether a clean, or putting one back, has the rows.
    var isCleaning: Bool { get }
    /// The path rule, which writes paths the way the window shows them.
    var policy: PathPolicy? { get }
    /// Removes a runtime through simctl. Whether simctl removed it.
    func removeRuntime(_ runtime: SimulatorRuntime) async -> Bool
    /// Deletes or erases each simulator through simctl. Whether simctl did
    /// them all.
    func perform(_ action: Simulator.Action, on simulators: [Simulator]) async -> Bool
    /// What removing a worktree would lose now; nil when it can't be removed.
    func loss(of worktree: GitWorktree) async -> WorktreeLoss?
    /// Removes a worktree someone was asked about, told of `accepted`.
    func removeWorktree(_ worktree: GitWorktree, accepting accepted: WorktreeLoss) async -> WorktreeRemoval
    /// Puts worktrees back from the Trash. What became of each, in order.
    func putBack(_ worktrees: [TrashedWorktree]) async -> [WorktreeReturn]
    /// What uses an emulator, or Gradle's folders, right now.
    func use(of entry: AndroidEntry) async -> AndroidUse
    /// Moves an emulator, or a folder in `~/.gradle`, to the Trash, and takes
    /// it off the list.
    func moveToTrash(_ entry: AndroidEntry) async -> AndroidRemoval
    /// Puts them back, in this order, and lists them again; `trashed` keeps
    /// those that can be tried again. nil when something else ran and none was
    /// tried.
    func putBack(_ trashed: inout [TrashedEntry]) async -> PutBackOutcome?
}

extension Listings {
    /// Why nothing listed can be removed or put back right now, or nil when it can.
    var removalBlock: LocalizedStringResource? {
        if self.isScanTaskRunning {
            return "Wait for the scan to finish."
        }
        if self.isCleaning {
            return "Wait for the clean or Put Back to finish."
        }
        return self.isRemovingListing ? "Wait for the last removal to finish." : nil
    }
}
