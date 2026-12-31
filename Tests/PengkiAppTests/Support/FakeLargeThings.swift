@testable import PengkiApp
@testable import PengkiKit

/// What a look for what else is big found, as a test sets it. It keeps the
/// folders each look was told to leave out.
@MainActor
final class FakeLargeThings: LargeThingsFinding {
    var look = LargeThingsLook.due
    var found: [FoundThing] = []
    var missed: [MissedFolder] = []
    private(set) var looks: [Set<String>] = []

    func look(besides listed: Set<String>) {
        self.looks.append(listed)
        self.look = .looking
    }
}
