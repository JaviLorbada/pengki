import Foundation
import PengkiKit

extension BigThing {
    /// One no other screen lists, with the folder it is in. macOS says when
    /// it last changed, not when it was last used, so it is never flagged.
    init(_ found: FoundThing, home: String, now: Date) {
        self.init(
            place: .found(path: found.thing.path, found.thing.kind),
            name: found.name,
            detail: LargeThingPlace(of: found.thing.path, home: home).title,
            leavesOut: found.thing.leavesOut,
            kilobytes: found.thing.kilobytes,
            freedKilobytes: found.thing.kilobytes,
            lastUse: found.isInTrash
                ? "In Trash"
                : found.thing.lastModified.map { "changed \(TimeAgo(now: now).text($0))" },
            recency: nil,
            status: found.isInTrash ? .done : .neutral,
            isInTrash: found.isInTrash,
        )
    }
}
