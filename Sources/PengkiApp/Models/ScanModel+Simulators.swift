import PengkiKit

/// Removing a simulator or a runtime, through simctl.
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
}
