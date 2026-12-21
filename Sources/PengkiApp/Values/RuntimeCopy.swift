import PengkiKit

/// The words the Simulator Runtimes screen uses for a runtime's flag.
extension SimulatorRuntime {
    /// "144 days unused, no simulators" for one flagged after `staleDays` or
    /// that no simulator uses, nil for the others.
    func badge(staleDays: Int) -> String? {
        guard let reason = self.flagReason(staleDays: staleDays) else {
            return nil
        }

        var parts: [String] = []
        if let days = self.daysSinceUsed, days >= staleDays {
            parts.append(DaysUnused(days).text)
        }
        if self.simulatorCount == 0 {
            parts.append("no simulators")
        }
        return parts.isEmpty ? reason : parts.joined(separator: ", ")
    }
}
