extension Engine {
    /// Why `thing` can't go to the Trash, whatever the person says; nil when it
    /// can. It looks only at the thing itself, so it is quick: `check(_:)` may
    /// still find another disk in it.
    public func protection(of thing: LargeThing) async -> LargeThingProtection? {
        LargeThingProtection(thing, policy: policy, places: self.largeThingsPlaces)
    }

    /// Looks at `thing` for a question about moving it to the Trash: what
    /// would go, with the git repositories and Xcode archives in it, and the
    /// programs that have it open.
    public func check(_ thing: LargeThing) async -> LargeThingCheck {
        if let protection = LargeThingProtection(thing, policy: policy, places: self.largeThingsPlaces) {
            return LargeThingCheck(protection: protection)
        }

        let before = FileID(thing.path)
        guard let (seen, holdsOtherDisk) = await LargeThingLook().look(through: thing.path) else {
            return LargeThingCheck(protection: nil)
        }
        guard !holdsOtherDisk else {
            return LargeThingCheck(protection: .otherDisk)
        }

        var contents = seen
        contents.cloud = CloudFolder(of: thing.path, home: policy.homeReal).name
        contents.programs = await self.tools.openFiles.programs(using: thing.path)
        guard !Task.isCancelled else {
            return LargeThingCheck(protection: nil)
        }

        // The look took a while: a folder above may be a link by now, and what
        // was found may be another's, when one took its place.
        if let protection = LargeThingProtection(thing, policy: policy, places: self.largeThingsPlaces) {
            return LargeThingCheck(protection: protection)
        }
        guard let before, FileID(thing.path) == before else {
            return LargeThingCheck(protection: .moved)
        }

        return LargeThingCheck(contents: contents, id: before)
    }

    /// Moves to the Trash the one thing someone picked and said yes to,
    /// whatever is in it, as long as the question said so. No clean takes one,
    /// and there is no way to delete it for good. Right before it goes it is
    /// looked at again: one with something the question didn't say, or that
    /// another replaced, stays, with what is there now to ask again.
    /// - Parameter told: what `check(_:)` found, as the question said it.
    public func moveToTrash(_ thing: LargeThing, told: LargeThingCheck) async -> LargeThingRemoval {
        let skipped = "Skipped \(policy.tilde(thing.path)):"
        let now = await self.check(thing)
        if let protection = now.protection {
            return .stayed(warning: "\(skipped) \(protection.reason)")
        }
        guard !Task.isCancelled, let contents = now.contents, let id = now.id else {
            return .stayed(warning: "\(skipped) it was stopped before it went.")
        }
        guard let said = told.contents else {
            return .changed(now, warning: "\(skipped) Pengki hadn't said what would go.")
        }
        guard told.id == id else {
            return .changed(now, warning: "\(skipped) something else took its place since Pengki asked.")
        }
        guard !contents.hasNews(since: said) else {
            return .changed(now, warning: "\(skipped) what is in it changed since Pengki asked.")
        }

        do {
            switch try self.trash(thing.path, approved: id) {
            case var .removed(removed):
                removed.date = self.dependencies.clock.now()
                removed.kilobytes = contents.measuredKilobytes
                removed.atLeast = !contents.isComplete
                return .moved(removed)
            case let .kept(warning):
                return .stayed(warning: warning)
            case .gone,
                 .skipped,
                 .failed:
                return .stayed(warning: "\(skipped) it couldn't be moved to the Trash.")
            }
        } catch {
            return .stayed(warning: "\(skipped) macOS didn't move it to the Trash.")
        }
    }

    /// Puts back what `moveToTrash` moved, where it was, as after a clean.
    public func putBack(moved removed: CleanOutcome.Removed) async -> PutBackOutcome {
        self.putBack(removed)
    }
}
