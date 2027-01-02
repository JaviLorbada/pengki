import Foundation
import Observation
import PengkiKit

/// The big things on the Mac that no other screen lists: files, folders, apps
/// and what apps keep. It looks for them when asked, once after each scan, and
/// moves one to the Trash after a question about that one. None is ever marked,
/// cleaned or counted as reclaimable.
@MainActor
@Observable
final class LargeThingsModel: LargeThingsFinding {
    private(set) var look = LargeThingsLook.due
    private(set) var found: [FoundThing] = []
    private(set) var missed: [MissedFolder] = []

    private let source: any WholeMacGiving
    private let apps: any AppFinding
    /// Where each one in the Trash is, and what Pengki listed in it, until it
    /// is put back or the app quits.
    @ObservationIgnored private var removed: [LargeThing.ID: (place: CleanOutcome.Removed, listed: ListedInside)] = [:]
    /// Those on their way back: a second Put Back would find them gone.
    @ObservationIgnored private var returning: Set<LargeThing.ID> = []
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

            self.found = self.besideTrashed(found)
            self.missed = all.missed
            self.look = .ended
        }
    }

    /// What a look found, and those in the Trash, still to put back. One found
    /// where another was isn't that one.
    private func besideTrashed(_ found: [FoundThing]) -> [FoundThing] {
        let paths = Set(found.map(\.id))
        self.removed = self.removed.filter { !paths.contains($0.key) }
        return found + self.found.filter { self.removed[$0.id] != nil }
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

// MARK: The Trash

extension LargeThingsModel: LargeThingMoving {
    func protection(of found: FoundThing) async -> LargeThingProtection? {
        await self.source.wholeMac?.protection(of: found.thing)
    }

    func check(_ found: FoundThing) async -> LargeThingCheck? {
        await self.source.wholeMac?.check(found.thing)
    }

    func moveToTrash(_ found: FoundThing, told: LargeThingCheck) async -> LargeThingRemoval? {
        // A look that saw it before it went would list it as if it were still there.
        guard self.look == .ended else {
            return nil
        }

        let listed = self.source.listed(inside: found.id)
        var removal: LargeThingRemoval?
        _ = await self.source.change(listed) { mac in
            await self.source.write {
                let answer = await mac.moveToTrash(found.thing, told: told)
                removal = answer
                guard case let .moved(removed) = answer else {
                    return nil
                }

                self.removed[found.id] = (removed, listed)
                self.setInTrash(true, found.id)
                return removed.largeThingLine(by: .app, at: Date())
            }
            return self.removed[found.id] != nil
        }
        return removal
    }

    func putBack(_ found: FoundThing) async -> PutBackOutcome? {
        guard self.look == .ended, let removed = self.removed[found.id], self.returning.insert(found.id).inserted else {
            return nil
        }

        defer { self.returning.remove(found.id) }
        var outcome: PutBackOutcome?
        _ = await self.source.change(removed.listed) { mac in
            await self.source.write {
                let answer = await mac.putBack(moved: removed.place)
                outcome = answer
                guard answer.restored.isEmpty else {
                    self.removed[found.id] = nil
                    self.setInTrash(false, found.id)
                    return removed.place.largeThingPutBackLine(by: .app, at: Date())
                }

                if !answer.missing.isEmpty || !answer.strays.isEmpty {
                    // Nothing Pengki knows of is there to put back any more.
                    self.removed[found.id] = nil
                    self.found.removeAll { $0.id == found.id }
                }
                return nil
            }
            return outcome?.restored.isEmpty == false
        }
        return outcome
    }

    private func setInTrash(_ isInTrash: Bool, _ id: LargeThing.ID) {
        if let index = self.found.firstIndex(where: { $0.id == id }) {
            self.found[index].isInTrash = isInTrash
        }
    }
}
