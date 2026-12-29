import Foundation
import PengkiKit

/// What a clean's question says of the folders it takes that had just changed,
/// since a build may be running in them: one by name, several by count.
struct RecentNote {
    /// "It changed 20 minutes ago, so something may be building in it.", with
    /// its name when others go too; empty when the clean takes none.
    let text: String

    /// The recent folders among `parts` of `result`, as of `now`.
    init(_ parts: [ItemPart], of result: ItemResult, now: Date) {
        let recent = parts.compactMap { part -> (name: String, lastChange: Date)? in
            guard case let .folder(path) = part, let folder = result.recentFolder(path) else {
                return nil
            }

            return (part.sentenceName(in: result), folder.lastChange)
        }
        guard let newest = recent.max(by: { $0.lastChange < $1.lastChange }) else {
            self.text = ""
            return
        }

        let ago = StatusText.relative(min(newest.lastChange, now), to: now)
        guard recent.count == 1 else {
            self.text = "\(recent.count) of the folders changed lately, \(newest.name) \(ago), "
                + "so something may be building in them."
            return
        }

        self.text = "\(parts.count == 1 ? "It" : newest.name) changed \(ago), so something may be building in it."
    }
}
