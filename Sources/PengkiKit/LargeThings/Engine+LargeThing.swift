extension Engine {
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
}
