import Foundation
import PengkiKit

/// The biggest single things the Overview's items hold in one list, what
/// frees the most first.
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
