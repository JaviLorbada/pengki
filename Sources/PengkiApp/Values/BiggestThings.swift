import Foundation
import PengkiKit

/// The biggest single things on the Mac in one list, whatever screen they
/// are on, and what else Pengki found, what frees the most first. macOS's own purgeable space and
/// snapshots aren't in it: Pengki can't free them.
struct BiggestThings {
    private let things: [BigThing]

    /// - Parameters:
    ///   - found: what no other screen lists.
    ///   - home: the home folder, resolved.
    ///   - staleDays: Settings' "Flag as unused after", in days.
    init(
        rows: [ScanRow],
        extras: Extras? = nil,
        android: AndroidReport? = nil,
        agents: [AgentTool]? = nil,
        found: [FoundThing] = [],
        home: String = "",
        running: Set<DeveloperApp>,
        now: Date,
        staleDays: Int,
    ) {
        // The Simulators screen lists the ones this item deletes, each on its own.
        var things = rows.filter { $0.item != .simulators }.flatMap {
            $0.bigThings(running: running, now: now, staleDays: staleDays)
        }
        if let extras {
            things += extras.xcodes.map { BigThing($0, staleDays: staleDays, now: now) }
            things += extras.runtimes.map { BigThing($0, staleDays: staleDays, now: now) }
            things += extras.simulators.map { BigThing($0, staleDays: staleDays, now: now) }
            things += extras.worktrees.map { BigThing($0, staleDays: staleDays, now: now) }
        }
        if let android {
            let screens: [(Screen, [AndroidEntry])] = [
                (.androidStudios, android.studios),
                (.androidSDK, android.sdkEntries + android.emulators),
                (.gradleCaches, android.gradleCaches),
            ]
            for (screen, entries) in screens {
                things += entries.map { BigThing($0, on: screen, staleDays: staleDays, now: now) }
            }
        }
        for tool in agents ?? [] {
            things += tool.parts.map { BigThing($0, of: tool) }
        }
        things += found.map { BigThing($0, home: home, now: now) }
        self.things = things.filter { $0.kilobytes > 0 }.sorted { $0.comes(before: $1) }
    }

    func list(_ filter: ThingsFilter) -> [BigThing] {
        self.things.filter(filter.includes)
    }
}
