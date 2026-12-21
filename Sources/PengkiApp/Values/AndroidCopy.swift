import Foundation
import PengkiKit

/// The words the Android screens use for an entry's flag.
extension AndroidEntry {
    /// "144 days unused" for a system image or an emulator flagged after
    /// `staleDays`, nil for the others.
    func badge(staleDays: Int, now: Date = Date()) -> String? {
        guard self.flagReason(staleDays: staleDays, now: now) != nil, let days = self.daysUnused(now: now) else {
            return nil
        }

        return DaysUnused(days).text
    }
}
