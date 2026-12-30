import PengkiKit

/// Removing what a scan listed, one at a time, and putting worktrees back.
extension ScanModel {
    /// Removes a runtime through simctl, then lists the extras again.
    /// Whether simctl removed it.
    func removeRuntime(_ runtime: SimulatorRuntime) async -> Bool {
        await self.removeListing { engine in
            await engine.removeRuntime(runtime)
        }
    }

    /// Deletes or erases each simulator through simctl, then lists the extras
    /// again if simctl did them all.
    func perform(_ action: Simulator.Action, on simulators: [Simulator]) async -> Bool {
        await self.removeListing { engine in
            await engine.perform(action, on: simulators) == simulators.count
        }
    }

    func loss(of worktree: GitWorktree) async -> WorktreeLoss? {
        await self.engine?.loss(of: worktree)
    }

    /// Puts worktrees back from the Trash, then lists the extras again.
    func putBack(_ worktrees: [TrashedWorktree]) async -> [WorktreeReturn] {
        var returns = worktrees.map { _ in WorktreeReturn.failed }
        await self.removeListing { engine in
            for (index, worktree) in worktrees.enumerated() {
                returns[index] = await engine.putBack(worktree)
            }
            return returns.contains(.back) || returns.contains(.incomplete)
        }
        return returns
    }
}
