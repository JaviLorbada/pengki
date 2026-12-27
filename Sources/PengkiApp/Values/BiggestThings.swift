import Foundation
import PengkiKit

/// The biggest single things on the Mac in one list, whatever screen they
/// are on, what frees the most first. macOS's own purgeable space and
/// snapshots aren't in it: Pengki can't free them.
struct BiggestThings {
    private let things: [BigThing]

    /// - Parameter staleDays: Settings' "Flag as unused after", in days.
    init(rows: [ScanRow], running: Set<DeveloperApp>, now: Date, staleDays: Int) {
        // The Simulators screen lists the ones this item deletes, each on its own.
        let things = rows.filter { $0.item != .simulators }.flatMap {
            $0.bigThings(running: running, now: now, staleDays: staleDays)
        }
        self.things = things.filter { $0.kilobytes > 0 }.sorted { $0.comes(before: $1) }
    }

    func list(_ filter: ThingsFilter) -> [BigThing] {
        self.things.filter(filter.includes)
    }
}
