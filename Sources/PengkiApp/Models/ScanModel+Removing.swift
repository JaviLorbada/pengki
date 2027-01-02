import PengkiKit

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
    }

    /// Removes with `remove`, when nothing else has the rows, then lists the
    /// extras again. Whether it removed anything.
    @discardableResult
    func removeListing(_ remove: (Engine) async -> Bool) async -> Bool {
        await self.takeRows(toMeasure: ListedInside(hasExtras: true), remove)
    }
}
