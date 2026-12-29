import Darwin
import Foundation
@testable import PengkiKit

/// Tells the time by the last change in a folder: its files' status change
/// times can't be set, so a test moves its clock instead.
struct FolderClock {
    /// When something in the folder last changed.
    let lastChange: Date

    init(after folder: String) {
        var newest = 0.0
        FileTree().walk(folder) { entry in
            if let time = entry.status?.st_ctimespec {
                newest = max(newest, Double(time.tv_sec) + Double(time.tv_nsec) / 1_000_000_000)
            }
            return .proceed
        }
        self.lastChange = Date(timeIntervalSince1970: newest)
    }

    /// The same in whole seconds, as a scan says it.
    var lastWholeSecond: Date {
        Date(timeIntervalSince1970: self.lastChange.timeIntervalSince1970.rounded(.down))
    }

    /// Two hours and ten milliseconds later: the folder has settled, and what
    /// changes in it from now on is new.
    var settled: Date {
        self.lastChange.addingTimeInterval(2 * 3600 + 0.01)
    }

    /// Ten milliseconds before two hours have passed: a build may still run.
    var almostSettled: Date {
        self.lastChange.addingTimeInterval(2 * 3600 - 0.01)
    }
}
