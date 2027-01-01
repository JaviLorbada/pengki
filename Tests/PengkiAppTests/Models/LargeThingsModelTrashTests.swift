import Foundation
import Testing
@testable import PengkiApp
@testable import PengkiKit

@MainActor
@Suite("Moving what else is big to the Trash and back")
struct LargeThingsModelTrashTests {
    private let mac: FakeWholeMac
    private let source: FakeWholeMacGiver
    private let trip = LargeThing(path: "/h/Movies/Trip.mov", kind: .video, kilobytes: 9000)
    private let old = LargeThing(path: "/h/Documents/Old", kind: .folder, kilobytes: 7000)
    private let now = Date(timeIntervalSince1970: 1_798_000_000)

    init() {
        self.mac = FakeWholeMac()
        self.source = FakeWholeMacGiver(self.mac)
    }

    /// The model once a look found the two.
    private func looked() async -> LargeThingsModel {
        let model = LargeThingsModel(source: self.source, apps: FakeAppFinder())
        await self.look(model, [self.trip, self.old])
        return model
    }

    private func look(_ model: LargeThingsModel, _ things: [LargeThing]) async {
        let looks = self.mac.looks.count
        model.look(besides: [])
        await Condition { self.mac.looks.count == looks + 1 }.met()
        self.mac.end(look: looks, LargeThings(things: things, missed: []))
        await Condition { model.look == .ended }.met()
    }

    /// The model with the video in the Trash.
    private func trashed() async throws -> LargeThingsModel {
        let model = await self.looked()
        self.mac.removal = .moved(CleanOutcome.Removed(
            original: self.trip.path,
            trashed: "/Trash/Trip.mov",
            date: self.now - 60,
            kilobytes: 9000,
            atLeast: false,
        ))
        _ = try await model.moveToTrash(#require(model.found.first), told: self.mac.check)
        return model
    }

    @Test
    func `one that went stays listed as in the Trash, and the record has its line`() async throws {
        let model = try await self.trashed()
        #expect(self.mac.told == [self.mac.check])
        #expect(model.found.map(\.isInTrash) == [true, false])
        let line = try #require(self.source.lines.first)
        #expect(self.source.lines.count == 1)
        #expect(line.item == nil && line.kilobytes == 9000 && line.to == .trash && line.by == .app)
        #expect(line.date == self.now - 60)
    }

    @Test
    func `one that came back is listed as before, and comes off the record`() async throws {
        let model = try await self.trashed()
        self.mac.putBack = PutBackOutcome(restored: [self.trip.path])
        _ = try await model.putBack(#require(model.found.first))
        #expect(model.found.map(\.isInTrash) == [false, false])
        #expect(self.source.lines.compactMap(\.change) == [9000, -9000])
        #expect(try await model.putBack(#require(model.found.first)) == nil, "it isn't in the Trash")
    }

    @Test
    func `a second Put Back while one is on its way does nothing, and what came back stays listed`() async throws {
        let model = try await self.trashed()
        let found = try #require(model.found.first)
        var second: [PutBackOutcome?] = []
        self.mac.whileMoving = {
            self.mac.whileMoving = {}
            // By then it has left the Trash.
            self.mac.putBack = PutBackOutcome(failed: [found.id], missing: [found.id])
            await second.append(model.putBack(found))
            self.mac.putBack = PutBackOutcome(restored: [found.id])
        }
        #expect(await model.putBack(found)?.restored == [found.id])
        #expect(second.count == 1 && second.first.flatMap(\.self) == nil)
        #expect(model.found.map(\.thing) == [self.trip, self.old])
        #expect(model.found.map(\.isInTrash) == [false, false])
        #expect(self.source.lines.compactMap(\.change) == [9000, -9000])
    }

    @Test
    func `one that stayed changes nothing, and writes nothing down`() async throws {
        let model = await self.looked()
        self.mac.removal = .stayed(warning: "Skipped")
        _ = try await model.moveToTrash(#require(model.found.first), told: self.mac.check)
        #expect(model.found.allSatisfy { !$0.isInTrash })
        #expect(self.source.lines.isEmpty)
    }

    @Test(arguments: [true, false])
    func `one that couldn't come back can be tried again, unless it left the Trash`(isMissing: Bool) async throws {
        let model = try await self.trashed()
        let path = self.trip.path
        self.mac.putBack = PutBackOutcome(failed: [path], missing: isMissing ? [path] : [])
        _ = try await model.putBack(#require(model.found.first))
        #expect(model.found.map(\.thing) == (isMissing ? [self.old] : [self.trip, self.old]))
        #expect(model.found.first?.isInTrash == !isMissing)
        #expect(self.source.lines.count == 1)
    }

    @Test
    func `after another scan it is still there to put back, unless something new has its place`() async throws {
        let model = try await self.trashed()
        model.scanStarted()
        await self.look(model, [self.old])
        #expect(model.found.map(\.thing) == [self.old, self.trip])
        #expect(model.found.last?.isInTrash == true)

        model.scanStarted()
        await self.look(model, [self.trip, self.old])
        #expect(model.found.map(\.isInTrash) == [false, false])
        #expect(try await model.putBack(#require(model.found.first)) == nil)
    }

    @Test
    func `nothing moves or comes back while a look runs, which may have seen it before`() async throws {
        let model = try await self.trashed()
        let found = model.found
        model.scanStarted()
        #expect(await model.moveToTrash(found[1], told: self.mac.check) == nil, "a look is due")
        model.look(besides: [])
        #expect(await model.moveToTrash(found[1], told: self.mac.check) == nil)
        #expect(await model.putBack(found[0]) == nil)
        #expect(self.mac.told.count == 1, "only the one before the look moved")
    }

    @Test
    func `a quit waits from the start of a move and of a Put Back, not only once they are written down`() async throws {
        var waits: [Bool] = []
        self.mac.whileMoving = { waits.append(self.source.isWriting) }
        let model = try await self.trashed()
        self.mac.putBack = PutBackOutcome(restored: [self.trip.path])
        _ = try await model.putBack(#require(model.found.first))
        #expect(waits == [true, true])
        #expect(!self.source.isWriting)
    }

    @Test
    func `what Pengki listed in one is measured again after it went, and after it is back`() async throws {
        let listed = ListedInside(items: [.nodeModules], hasExtras: true)
        self.source.listed = listed
        let model = try await self.trashed()
        #expect(self.source.measuredAgain == [listed])

        // Nothing is listed in it while it is in the Trash.
        self.source.listed = ListedInside()
        self.mac.putBack = PutBackOutcome(restored: [self.trip.path])
        _ = try await model.putBack(#require(model.found.first))
        #expect(self.source.measuredAgain == [listed, listed])
    }
}
