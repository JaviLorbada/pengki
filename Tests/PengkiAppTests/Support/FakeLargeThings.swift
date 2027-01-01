@testable import PengkiApp
@testable import PengkiKit

/// What a look for what else is big found, as a test sets it. It keeps the
/// folders each look was told to leave out. It moves nothing anywhere: it
/// answers as the test says, and keeps what it was asked.
@MainActor
final class FakeLargeThings: LargeThingsFinding, LargeThingMoving {
    var look = LargeThingsLook.due
    var found: [FoundThing] = []
    var missed: [MissedFolder] = []
    private(set) var looks: [Set<String>] = []
    var protection: LargeThingProtection?
    /// What the next checks and moves say, one after another.
    var checks: [LargeThingCheck] = []
    var removals: [LargeThingRemoval] = []
    var outcome = PutBackOutcome()
    /// Run while a check is on its way.
    var whileChecking: () -> Void = {}
    /// What each move was told the question said.
    private(set) var told: [LargeThingCheck] = []
    private(set) var putBacks: [String] = []

    func look(besides listed: Set<String>) {
        self.looks.append(listed)
        self.look = .looking
    }

    func protection(of found: FoundThing) async -> LargeThingProtection? {
        self.protection
    }

    func check(_ found: FoundThing) async -> LargeThingCheck? {
        self.whileChecking()
        return self.checks.isEmpty ? nil : self.checks.removeFirst()
    }

    func moveToTrash(_ found: FoundThing, told: LargeThingCheck) async -> LargeThingRemoval? {
        self.told.append(told)
        return self.removals.isEmpty ? nil : self.removals.removeFirst()
    }

    func putBack(_ found: FoundThing) async -> PutBackOutcome? {
        self.putBacks.append(found.id)
        return self.outcome
    }
}
