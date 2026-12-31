import Observation
import PengkiKit

/// The big things on the Mac that no other screen lists: files, folders, apps
/// and what apps keep. It looks for them when asked, once after each scan, and
/// only lists them: none is ever marked, cleaned or counted as reclaimable.
@MainActor
@Observable
final class LargeThingsModel: LargeThingsFinding {
    private(set) var look = LargeThingsLook.due
    private(set) var found: [FoundThing] = []
    private(set) var missed: [MissedFolder] = []

    private let source: any WholeMacGiving
    private let apps: any AppFinding
    @ObservationIgnored private var task: Task<Void, Never>?
    /// The number of the latest look: only that one changes this model.
    @ObservationIgnored private var latest = 0

    init(source: any WholeMacGiving, apps: any AppFinding) {
        self.source = source
        self.apps = apps
    }

    /// A scan started: what was found stays until the next look ends, and that
    /// look is due once the scan is done.
    func scanStarted() {
        self.task?.cancel()
        self.latest += 1
        self.look = .due
    }

    func look(besides listed: Set<String>) {
        guard self.look == .due, let mac = self.source.wholeMac else {
            return
        }

        self.look = .looking
        let number = self.latest
        self.task = Task(priority: .utility) {
            guard let all = await mac.largeThings(besides: listed) else {
                return
            }

            let found = await self.named(all.things)
            guard number == self.latest else {
                return
            }

            self.found = found
            self.missed = all.missed
            self.look = .ended
        }
    }

    /// `things`, each app's data with the app that keeps it.
    private func named(_ things: [LargeThing]) async -> [FoundThing] {
        var found: [FoundThing] = []
        for thing in things {
            let app = thing.kind == .appData ? await self.apps.app(keeping: thing.path) : nil
            found.append(FoundThing(thing: thing, app: app))
        }
        return found
    }
}
