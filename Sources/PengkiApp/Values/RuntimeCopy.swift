import Foundation
import PengkiKit

/// The words the Simulator Runtimes screen uses for a runtime's flag, and for
/// the button that removes it.
extension SimulatorRuntime {
    /// Xcode downloads it again, also most betas, and the simulators that use
    /// it keep their apps and data meanwhile.
    var removalAction: QuestionAction {
        QuestionAction(title: "Remove Runtime", outcome: .canComeBack)
    }

    /// "used 4 months ago", or "never used", as its row says it.
    func lastUse(now: Date = Date()) -> String {
        self.lastUsedDay.map { "used \(TimeAgo(now: now).text(day: $0))" } ?? "never used"
    }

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
