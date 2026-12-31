import PengkiKit

/// The big things no other screen lists, as the biggest things' screen reads
/// and asks for them.
///
/// `LargeThingsModel` conforms. `BiggestThingsViewModel` takes it, so its
/// tests hand it a fake with the things they need.
@MainActor
protocol LargeThingsFinding: AnyObject {
    /// How far the look got.
    var look: LargeThingsLook { get }
    /// What the last look found, the biggest first.
    var found: [FoundThing] { get }
    /// The folders it has no size for.
    var missed: [MissedFolder] { get }
    /// Looks through the Mac, but not in the folders `listed`, when a look is due.
    func look(besides listed: Set<String>)
}
