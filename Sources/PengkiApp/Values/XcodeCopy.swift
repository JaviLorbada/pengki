import Foundation
import PengkiKit

/// The words the Xcodes screen uses for when an Xcode was last opened.
extension InstalledXcode {
    /// "opened 4 months ago", as its row says it.
    func lastUse(now: Date = Date()) -> String {
        self.lastOpened.map { "opened \(TimeAgo(now: now).text($0))" } ?? "last opened unknown"
    }

    /// "Last opened on 2026-07-08, 98 days ago.", as the inspector says it.
    func usage(now: Date = Date()) -> String {
        self.lastOpened.map { "Last opened on \(DatedUse($0, now: now).text)." }
            ?? "Spotlight doesn't know when it was last opened."
    }
}
