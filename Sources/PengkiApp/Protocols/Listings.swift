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
    /// Whether a scan is still running, its listings included. Nothing
    /// listed can be removed until it ends.
    var isScanTaskRunning: Bool { get }
    /// The path rule, which writes paths the way the window shows them.
    var policy: PathPolicy? { get }
    /// Removes a runtime through simctl. Whether simctl removed it.
    func removeRuntime(_ runtime: SimulatorRuntime) async -> Bool
    /// Deletes or erases one simulator through simctl, which shuts a running
    /// one down first. How it went.
    func perform(_ action: Simulator.Action, on simulator: Simulator) async -> Simulator.Outcome
    /// Deletes or erases each simulator through simctl. Whether simctl did
    /// them all.
    func perform(_ action: Simulator.Action, on simulators: [Simulator]) async -> Bool
    /// Removes a worktree with git, unless another disk is mounted in it.
    func removeWorktree(_ worktree: GitWorktree) async -> WorktreeRemoval
}

extension Listings {
    /// Why nothing listed can be removed right now, or nil when it can.
    var removalBlock: LocalizedStringResource? {
        self.isScanTaskRunning ? "Wait for the scan to finish." : nil
    }
}
