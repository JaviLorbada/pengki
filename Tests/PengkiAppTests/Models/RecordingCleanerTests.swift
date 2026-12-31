import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// What the app writes down as it cleans and puts back, with the real models
/// on a fake home.
@MainActor
@Suite("Writing down what was cleaned")
struct RecordingCleanerTests {
    private let fake = FakeApp()

    @Test(arguments: FakeCleanedRecord.Answer.allCases)
    func `each clean and Put Back asks for a line, and goes on whatever becomes of it`(
        answer: FakeCleanedRecord.Answer,
    ) async throws {
        self.fake.record.answer = answer
        let folder = self.fake.write(64, to: ".npm/_cacache")
        let app = await self.fake.scannedApp()
        let kilobytes = try #require(app.scan.rows[.npmCache]?.kilobytes)

        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned && !app.scan.isCleaning }.met()
        await Condition { self.fake.record.lines.count == 1 }.met()
        await app.cleaning.putBack(.npmCache)
        await Condition { self.fake.record.lines.count == 2 }.met()
        #expect(FileManager.default.fileExists(atPath: folder))
        #expect(app.cleaning.cleanNotice == nil)
        #expect(app.scan.warnings.isEmpty)

        let lines = self.fake.record.lines
        #expect(lines.map(\.change) == [kilobytes, -kilobytes])
        #expect(lines.map(\.counted) == [lines.first?.date, lines.first?.date])
        #expect(lines.allSatisfy { $0.item == .npmCache && $0.to == .trash && $0.by == .app })
    }

    @Test
    func `the Cleaned screen adds up what a clean took, and takes off what is put back`() async {
        self.fake.write(64, to: ".npm/_cacache")
        let app = await self.fake.scannedApp()
        await app.cleaned.refresh()
        #expect(app.cleaned.summary?.figures().number == "Nothing yet")

        await app.cleaning.requestClean([.npmCache])
        await Condition { app.cleaned.summary?.whole.sum?.kilobytes == 64 }.met()
        await Condition { !app.scan.isCleaning }.met()
        await app.cleaning.putBack(.npmCache)
        await Condition { app.cleaned.summary?.whole.sum?.putBack == 64 }.met()
        #expect(app.cleaned.summary?.whole.sum?.kilobytes == 0)
    }

    @Test
    func `parts, and folders Xcode didn't make, are written down too`() async throws {
        self.fake.write(64, to: "Developer/ModuleCache.noindex")
        self.fake.write(32, to: "Developer/Notes")
        let app = await self.fake.scannedApp(derivedData: "\(self.fake.home.path)/Developer")
        let result = try #require(app.scan.rows[.derivedData]?.result)
        let notes = try #require(result.unrecognized?.first)

        let cleaner = try #require(app.scan.beginCleaning())
        _ = await cleaner.clean([.moduleCache], of: result, mode: .trash, progress: nil)
        await Condition { self.fake.record.lines.count == 1 }.met()
        _ = await cleaner.clean(notes, of: result, told: app.scan.check(notes))
        await Condition { self.fake.record.lines.count == 2 }.met()
        #expect(self.fake.record.lines.map(\.kilobytes) == [64, nil])
    }

    @Test
    func `what comes back after another scan still comes off the clean it was in`() async throws {
        self.fake.write(64, to: ".npm/_cacache")
        let app = await self.fake.scannedApp()
        let kilobytes = try #require(app.scan.rows[.npmCache]?.kilobytes)
        await app.cleaning.requestClean([.npmCache])
        await Condition { app.scan.rows[.npmCache]?.state == .cleaned && !app.scan.isCleaning }.met()
        await app.scan.scanAndWait()

        try await app.cleaning.putBack(#require(app.cleaning.earlierCleans(of: .npmCache).first), of: .npmCache)
        await Condition { self.fake.record.lines.count == 2 }.met()
        let lines = self.fake.record.lines
        #expect(lines.map(\.change) == [kilobytes, -kilobytes])
        #expect(lines.map(\.counted) == [lines.first?.date, lines.first?.date])
    }

    @Test(arguments: [false, true], [false, true])
    func `after a delete that stopped halfway, a folder has no amount until it is measured again`(
        alone: Bool,
        linkedElsewhere: Bool,
    ) async throws {
        let taken = self.fake.write(48, to: ".npm/_cacache/a")
        let locked = self.fake.write(16, to: ".npm/_cacache/b")
        if linkedElsewhere {
            // With another name outside, taking it frees nothing.
            try FileManager.default.linkItem(atPath: "\(taken)/blob", toPath: "\(self.fake.home.path)/blob")
        }
        let app = await self.fake.scannedApp()
        let result = try #require(app.scan.rows[.npmCache]?.result)
        try #require(result.kilobytes == 64)

        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked)
        _ = await app.scan.beginCleaning()?.clean(result, mode: .delete, progress: nil)
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked)
        await app.scan.measureAgain(.toolCaches)
        app.scan.endCleaning(warnings: [])
        #expect(app.scan.rows[.npmCache]?.result == result, "what the row shows stays as it was")

        let cleaner = try #require(app.scan.beginCleaning())
        let trashed = await cleaner.clean(result, mode: .trash, progress: nil)
        _ = await cleaner.putBack(trashed)
        if alone {
            await app.scan.measureAgain(.npmCache)
        }
        app.scan.endCleaning(warnings: [])
        if !alone {
            await app.scan.scanAndWait()
        }
        let left = try #require(app.scan.rows[.npmCache]?.result)
        _ = await app.scan.beginCleaning()?.clean(left, mode: .trash, progress: nil)

        await Condition { self.fake.record.lines.count == 4 }.met()
        let lines = self.fake.record.lines.sorted { $0.date < $1.date }
        #expect(lines.map(\.change) == [nil, nil, nil, 16])
        #expect(lines.map(\.atLeast) == [true, true, true, false])
    }

    /// The limit counts from the start of the run, the whole queue for the main
    /// actor included.
    @Test(.timeLimit(.minutes(5)))
    func `the record is the home's own file, and a clean that takes nothing leaves it alone`() async throws {
        self.fake.write(64, to: ".npm/_cacache")
        let scan = ScanModel(
            environment: self.fake.environment(),
            store: InMemoryScanStore(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            dependencies: Dependencies(tools: .unavailable),
        )
        await scan.scanAndWait()
        let result = try #require(scan.rows[.npmCache]?.result)
        let cleaner = try #require(scan.beginCleaning())
        // This Trash refuses everything.
        #expect(await cleaner.clean(result, mode: .trash, progress: nil).failed == result.paths)
        let deleted = await cleaner.clean(result, mode: .delete, progress: nil)
        try #require(deleted.removed.map(\.original) == result.paths, "\(deleted.warnings)")

        let file = CleanedFile(home: self.fake.home.path)
        // Nothing tells when it is written, as nothing waits for it. It counts
        // looks, not time, as each waits its turn on the main actor.
        var lines: [CleanedLine] = []
        for _ in 0..<6000 where lines.isEmpty {
            try await Task.sleep(for: .milliseconds(10))
            lines = try await file.load().lines
        }
        #expect(lines.map(\.to) == [.forGood])
        #expect(lines.map(\.kilobytes) == [result.kilobytes])
        scan.endCleaning(warnings: [])
    }
}
