import PengkiKit
import SwiftUI

/// Removing what a scan listed, one at a time, putting worktrees back, and
/// moving what else is big.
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

    /// Removes a worktree, takes it off the list and lists the extras again. One
    /// that got another disk stays, and its row says so.
    func removeWorktree(_ worktree: GitWorktree, accepting accepted: WorktreeLoss) async -> WorktreeRemoval {
        var removal = WorktreeRemoval.failed
        await self.removeListing { engine in
            removal = await engine.removeWorktree(worktree, accepting: accepted)
            guard removal.isGone else {
                return false
            }

            let others = self.extras?.worktrees.filter { $0.id != worktree.id } ?? []
            withAnimation(Motion.animation()) { self.show(worktrees: others) }
            return true
        }
        if case let .holdsMore(loss) = removal, let worktrees = self.extras?.worktrees {
            self.show(worktrees: worktrees.map {
                $0.id == worktree.id ? $0.replacing(mountedDisks: loss.mountedDisks) : $0
            })
        }
        return removal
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

    func change(_ listed: ListedInside, with change: (any WholeMac) async -> Bool) async -> Bool {
        await self.takeRows(toMeasure: listed) { await change($0) }
    }

    /// Measures and lists again what is `listed`, after something in it moved.
    func readAgain(_ listed: ListedInside, with engine: Engine) async {
        for item in self.scanOrder where listed.items.contains(item) {
            self.onMeasuringAgain?(item)
            await self.measureAgain(item)
            self.onMeasuredAgain?(item)
        }
        if !listed.items.isEmpty {
            self.saveScan()
        }
        if listed.hasExtras {
            await self.listExtrasAgain(engine)
        }
        if listed.hasAndroid {
            await self.listAndroidAgain(engine)
        }
        if listed.hasAgents {
            await self.listAgentsAgain(engine)
        }
    }

    /// Removes with `remove`, when nothing else has the rows, then lists the
    /// extras again. Whether it removed anything.
    @discardableResult
    func removeListing(_ remove: (Engine) async -> Bool) async -> Bool {
        await self.takeRows(toMeasure: ListedInside(hasExtras: true), remove)
    }
}
