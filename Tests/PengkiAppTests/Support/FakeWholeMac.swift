import Observation
@testable import PengkiApp
@testable import PengkiKit

/// A Mac whose big things a test names. Each look keeps the folders it was
/// told to leave out, and waits until the test answers it. What it is asked to
/// move only counts as moved: no disk is touched.
@MainActor
@Observable
final class FakeWholeMac: WholeMac {
    private(set) var looks: [Set<String>] = []
    private var answers: [CheckedContinuation<LargeThings?, Never>] = []
    var protection: LargeThingProtection?
    /// What the next checks, moves and Put Backs say.
    var check = LargeThingCheck(protection: nil)
    var removal = LargeThingRemoval.stayed(warning: "")
    var putBack = PutBackOutcome()
    /// Run while a move or a Put Back is on its way.
    var whileMoving: () async -> Void = {}
    /// What each move was told the question said.
    private(set) var told: [LargeThingCheck] = []

    func largeThings(besides listed: Set<String>) async -> LargeThings? {
        self.looks.append(listed)
        return await withCheckedContinuation { self.answers.append($0) }
    }

    /// Ends a look, the first unless another is named: nil as a cancelled one ends.
    func end(look: Int = 0, _ things: LargeThings?) {
        self.answers[look].resume(returning: things)
    }

    func protection(of thing: LargeThing) async -> LargeThingProtection? {
        self.protection
    }

    func check(_ thing: LargeThing) async -> LargeThingCheck {
        self.check
    }

    func moveToTrash(_ thing: LargeThing, told: LargeThingCheck) async -> LargeThingRemoval {
        self.told.append(told)
        await self.whileMoving()
        return self.removal
    }

    func putBack(moved removed: CleanOutcome.Removed) async -> PutBackOutcome {
        await self.whileMoving()
        return self.putBack
    }
}
