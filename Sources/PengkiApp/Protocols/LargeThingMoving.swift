import PengkiKit

/// Moving one of the big things no other screen lists to the Trash and back,
/// as the biggest things' screen asks for it. Each answer is nil without a
/// home folder to scan.
///
/// `LargeThingsModel` conforms. `BiggestThingsViewModel` takes it for its
/// `BigThingRemoval`, whose tests hand it a fake, so nothing moves.
@MainActor
protocol LargeThingMoving: AnyObject {
    /// Why `found` can't go to the Trash; nil when it can.
    func protection(of found: FoundThing) async -> LargeThingProtection?
    /// Looks all through `found` for what would go with it.
    func check(_ found: FoundThing) async -> LargeThingCheck?
    /// Moves `found` to the Trash, when it is still as the question `told`.
    func moveToTrash(_ found: FoundThing, told: LargeThingCheck) async -> LargeThingRemoval?
    /// Moves `found` back where it was. One that isn't in the Trash any more
    /// leaves the list.
    func putBack(_ found: FoundThing) async -> PutBackOutcome?
}
