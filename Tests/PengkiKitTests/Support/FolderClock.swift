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

    /// A day and ten milliseconds later: the folder has settled, and what
    /// changes in it from now on is new.
    var aDayOn: Date {
        self.lastChange.addingTimeInterval(86400 + 0.01)
    }
}
