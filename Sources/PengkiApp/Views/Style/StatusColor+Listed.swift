import Foundation
import PengkiKit

/// What the dot and the bar say about each kind of thing the screens beside
/// the Overview list. Its row, its inspector and its line in the biggest
/// things read it here, so one thing never has two colors.
extension StatusColor {
    /// The one in use has a badge for it, and none is flagged.
    init(_: InstalledXcode) {
        self = .neutral
    }

    init(_ runtime: SimulatorRuntime, staleDays: Int) {
        self.init(flagged: runtime.badge(staleDays: staleDays) != nil)
    }

    /// A booted one has a badge for it.
    init(_ simulator: Simulator, staleDays: Int) {
        self.init(flagged: simulator.badge(staleDays: staleDays) != nil)
    }

    init(_ worktree: GitWorktree, staleDays: Int, now: Date = Date()) {
        self.init(flagged: worktree.badge(staleDays: staleDays, now: now) != nil)
    }

    init(_ entry: AndroidEntry, staleDays: Int, now: Date = Date()) {
        self.init(flagged: entry.badge(staleDays: staleDays, now: now) != nil)
    }

    /// Nothing says when a coding agent last used what it keeps.
    init(_: AgentPart) {
        self = .neutral
    }
}
