import PengkiKit

/// What looks for the big things no screen lists, looks through one, and moves
/// one to the Trash and back: the kit's `Engine`, as `LargeThingsModel` sees
/// it. Its tests hand it a fake that never touches the disk.
protocol WholeMac: Sendable {
    /// The big things beside the folders `listed`, resolved; nil when the
    /// task was cancelled.
    func largeThings(besides listed: Set<String>) async -> LargeThings?
    /// Why one can't go to the Trash; nil when it can.
    func protection(of thing: LargeThing) async -> LargeThingProtection?
    /// What would go with one, for the question about it.
    func check(_ thing: LargeThing) async -> LargeThingCheck
    /// Moves one to the Trash, when it is still as the question told.
    func moveToTrash(_ thing: LargeThing, told: LargeThingCheck) async -> LargeThingRemoval
    /// Moves one back where it was.
    func putBack(moved removed: CleanOutcome.Removed) async -> PutBackOutcome
}

extension Engine: WholeMac {}
