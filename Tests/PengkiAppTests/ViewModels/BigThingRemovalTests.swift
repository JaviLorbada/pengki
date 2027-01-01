import Foundation
import Testing
@testable import PengkiApp
@testable import PengkiKit

@MainActor
@Suite("Moving one of the biggest things to the Trash")
struct BigThingRemovalTests {
    private let large = FakeLargeThings()
    private let listings = FakeListings()
    private let trip = FoundThing(thing: LargeThing(path: "/h/Movies/Trip.mov", kind: .video, kilobytes: 9000))

    private func removal() -> BigThingRemoval {
        self.large.look = .ended
        return BigThingRemoval(large: self.large, listings: self.listings)
    }

    private func check(programs: [String] = []) throws -> LargeThingCheck {
        try LargeThingCheck(
            contents: LargeThingContents(kilobytes: 9000, programs: programs),
            id: #require(FileID(NSTemporaryDirectory())),
        )
    }

    private var moved: LargeThingRemoval {
        .moved(CleanOutcome.Removed(original: self.trip.id, trashed: "/Trash/Trip.mov"))
    }

    @Test
    func `it looks first, asks with what it found, and a yes moves that`() async throws {
        let removal = self.removal()
        let check = try self.check(programs: ["Atlas"])
        self.large.checks = [check]
        self.large.whileChecking = { #expect(removal.busy?.id == self.trip.id && removal.block != nil) }
        await removal.ask(about: self.trip)
        let asked = try #require(removal.asked)
        #expect(asked.question.cautions.first?.hasPrefix("Atlas has it open.") == true)
        #expect(self.large.told.isEmpty)
        #expect(removal.busy == nil)

        self.large.removals = [self.moved]
        await removal.confirm(asked)
        #expect(self.large.told == [check])
        #expect(removal.asked == nil && removal.problem == nil)
    }

    @Test
    func `a no moves nothing`() async throws {
        let removal = self.removal()
        self.large.checks = try [self.check()]
        await removal.ask(about: self.trip)
        removal.dismiss()
        #expect(removal.asked == nil)
        #expect(self.large.told.isEmpty)
    }

    @Test
    func `what the question didn't say is asked about again`() async throws {
        let removal = self.removal()
        let more = try self.check(programs: ["Atlas"])
        self.large.checks = try [self.check()]
        self.large.removals = [.changed(more, warning: "Skipped")]
        await removal.ask(about: self.trip)
        try await removal.confirm(#require(removal.asked))
        #expect(removal.asked?.told == more)
        #expect(removal.asked?.question.cautions.first == "It changed since you answered, so Pengki asks again.")
    }

    @Test
    func `one that can't go is never asked about, and the inspector says why`() async {
        let removal = self.removal()
        #expect(removal.verdict(on: self.trip) == nil)
        await removal.inspect(self.trip)
        #expect(removal.verdict(on: self.trip) == .canGo)

        self.large.protection = .administrator
        await removal.inspect(self.trip)
        let reason = "Pengki can't move it to the Trash: it needs an administrator's password, which Finder asks for."
        #expect(removal.verdict(on: self.trip) == .stays(because: reason))

        self.large.checks = [LargeThingCheck(protection: .otherDisk)]
        await removal.ask(about: self.trip)
        #expect(removal.asked == nil)
        #expect(removal.problem?.contains("another disk") == true)
        await removal.ask(about: self.trip)
        #expect(removal.problem == "“Trip.mov” stays. Pengki couldn't look at it.")
    }

    @Test
    func `one that stayed after the yes says why`() async throws {
        let removal = self.removal()
        self.large.checks = try [self.check()]
        self.large.removals = [.stayed(warning: "Skipped ~/Movies/Trip.mov: it isn't there any more.")]
        await removal.ask(about: self.trip)
        try await removal.confirm(#require(removal.asked))
        #expect(removal.problem == "Skipped ~/Movies/Trip.mov: it isn't there any more.")
    }

    @Test
    func `nothing moves while a scan, a clean or a look runs, also after the question`() async throws {
        let removal = self.removal()
        self.large.checks = try [self.check(), self.check()]
        await removal.ask(about: self.trip)
        let asked = try #require(removal.asked)
        self.large.look = .looking
        await removal.confirm(asked)
        #expect(removal.problem == "Wait for Pengki to finish looking.")
        await removal.putBack(self.trip)

        self.large.look = .ended
        self.listings.isScanTaskRunning = true
        await removal.ask(about: self.trip)
        #expect(removal.asked == nil)
        #expect(self.large.told.isEmpty && self.large.putBacks.isEmpty)
    }

    @Test(arguments: [
        (PutBackOutcome(restored: ["/x"]), nil), (PutBackOutcome(failed: ["/x"]), "Couldn't put back “Trip.mov”."),
        (PutBackOutcome(failed: ["/x"], strays: ["/x"]), "Something else is now where “Trip.mov” was."),
        (PutBackOutcome(failed: ["/x"], replaced: ["/x"]), "Something new is where “Trip.mov” was"),
        (PutBackOutcome(failed: ["/x"], missing: ["/x"]), "“Trip.mov” is no longer in the Trash"),
    ])
    func `Put Back says what kept one from coming back`(outcome: PutBackOutcome, start: String?) async {
        let removal = self.removal()
        self.large.outcome = outcome
        await removal.putBack(self.trip)
        #expect(self.large.putBacks == [self.trip.id])
        #expect(start.map { removal.problem?.hasPrefix($0) == true } ?? (removal.problem == nil))
    }
}
