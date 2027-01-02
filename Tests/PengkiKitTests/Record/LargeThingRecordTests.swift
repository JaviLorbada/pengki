import Foundation
import Testing
@testable import PengkiKit

@Suite("A big thing in the record of what was cleaned")
struct LargeThingRecordTests {
    private let mac = FakeMac()
    private let went = Date(timeIntervalSince1970: 1_798_000_000)
    private let later = Date(timeIntervalSince1970: 1_798_003_600)

    /// What a move to the Trash took, with all of it seen or not, or none.
    private func moved(isComplete: Bool, isUnread: Bool = false) async throws -> CleanOutcome.Removed {
        let engine = try self.mac.engine(includeExtras: false, clock: FixedClock(date: self.went))
        let thing = LargeThing(path: "\(engine.policy.homeReal)/Work/Trip", kind: .folder, kilobytes: 1)
        self.mac.home.writeZeros("\(thing.path)/film", kilobytes: 300)
        self.mac.home.mkdir("\(thing.path)/Closed")
        unsafe chmod("\(thing.path)/Closed", isComplete ? 0o755 : 0)
        unsafe chmod(thing.path, isUnread ? 0o300 : 0o755)
        let removal = await engine.moveToTrash(thing, told: engine.check(thing))
        guard case let .moved(removed) = removal, let trashed = removed.trashed else {
            Issue.record("\(removal)")
            throw CancellationError()
        }

        unsafe chmod(trashed, 0o755)
        unsafe chmod("\(trashed)/Closed", 0o755)
        return removed
    }

    @Test(arguments: [true, false])
    func `a move is a line with what the question measured, and a Put Back takes it off that day`(
        isComplete: Bool,
    ) async throws {
        let removed = try await self.moved(isComplete: isComplete)
        let line = removed.largeThingLine(by: .app, at: self.later)
        #expect(line.item == nil)
        #expect(line.date == self.went)
        #expect(line.kilobytes == 300)
        #expect(line.atLeast == !isComplete)
        #expect(line.to == .trash)

        let back = removed.largeThingPutBackLine(by: .app, at: self.later)
        #expect(back.date == self.later)
        #expect(back.counted == self.went)
        #expect(back.change == -300)
    }

    @Test
    func `one Pengki couldn't look in has no number in the file, also once it is back`() async throws {
        let removed = try await self.moved(isComplete: false, isUnread: true)
        let lines = [
            removed.largeThingLine(by: .app, at: self.later),
            removed.largeThingPutBackLine(by: .app, at: self.later),
        ]
        let file = CleanedFile(home: self.mac.home.home, clock: FixedClock(date: self.later))
        try await file.add(lines)
        #expect(try !String(contentsOf: file.url, encoding: .utf8).contains("kilobytes"))
        #expect(try await file.load() == CleanedHistory(lines: lines))
        #expect(lines.map(\.change) == [nil, nil])
    }

    @Test
    func `the file says only that it was a big thing, in a word older Pengkis take for a newer one's`() async throws {
        let file = CleanedFile(home: self.mac.home.home, clock: FixedClock(date: self.later))
        let line = try await self.moved(isComplete: true).largeThingLine(by: .app, at: self.later)
        try await file.add([line])
        #expect(try String(contentsOf: file.url, encoding: .utf8) == """

        {"atLeast":false,"by":"app","date":"2026-12-23T04:26:40Z","item":"large-thing","kilobytes":300,\
        "to":"trash","version":1}

        """)
        #expect(try await file.load() == CleanedHistory(lines: [line]))
        #expect(Item(rawValue: "large-thing") == nil)
    }
}
