import Foundation
import Synchronization
import Testing
@testable import PengkiKit

/// What each clean and Put Back adds to the record, with the real engine on a
/// fake home.
@Suite("What a clean adds to the record")
struct CleanOutcomeRecordTests {
    private let mac = FakeMac()
    private let now = Date()

    private func cache(_ path: String) -> String {
        self.mac.home.path("Library/Caches/\(path)")
    }

    /// The tool caches: 48 and 16 KB in CocoaPods, and 32 in Sourcery.
    private func scanned() async throws -> (Engine, ItemResult) {
        for (path, kilobytes) in [("CocoaPods/a", 48), ("CocoaPods/b", 16), ("Sourcery/c", 32)] {
            self.mac.home.writeZeros(self.cache(path), kilobytes: kilobytes)
        }
        let engine = try self.mac.engine(includeExtras: false)
        let result = try #require(await engine.scan().collected().result(.toolCaches))
        try #require(result.kilobytes == 96)
        return (engine, result)
    }

    @Test(arguments: [false, true])
    func `a folder that only went in part has no amount, and those that went whole keep theirs`(
        linkedElsewhere: Bool,
    ) async throws {
        let (engine, result) = try await self.scanned()
        // With another name outside, the file that goes frees nothing.
        let link = { (name: String) in
            if linkedElsewhere {
                let outside = self.mac.home.outside(name)
                try FileManager.default.linkItem(atPath: self.cache("CocoaPods/a"), toPath: outside)
            }
        }
        let locked = self.cache("CocoaPods/b")
        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked)
        try link("first")
        let both = await engine.clean(result, mode: .delete)
        self.mac.home.writeZeros(self.cache("CocoaPods/a"), kilobytes: 48)
        try link("second")
        let alone = await engine.clean([.folder(result.paths[0])], of: result, mode: .delete).outcome
        let nothing = await engine.clean(result, mode: .delete)
        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked)

        let lines = [both, alone].compactMap { $0.line(of: result, by: .app, at: self.now) }
        #expect(lines.map(\.kilobytes) == [32, nil])
        #expect(lines.map(\.atLeast) == [true, true])
        #expect(lines.map(\.to) == [.forGood, .forGood])
        #expect(nothing.failed == [result.paths[0]])
        #expect(nothing.line(of: result, by: .app, at: self.now) == nil, "nothing could go")

        // The first try took some, and the second found a reason to keep it.
        var kept = CleanOutcome(item: result.item, mode: .delete)
        kept.skipped = result.paths
        kept = kept.weighed(against: result, deleted: [result.paths[0]: 8 * 1024], uncounted: [], at: self.now)
        #expect(kept.stopped == [result.paths[0]])
    }

    @Test(arguments: [("", nil), ("/b", nil), ("/..", nil), ("2", 64)])
    func `a clean of what an earlier one took some of, or of what is in or around it, has no amount`(
        stopped: String,
        kilobytes: Int64?,
    ) async throws {
        let (engine, result) = try await self.scanned()
        let folder = result.paths[0]
        let outcome = await engine.clean([.folder(folder)], of: result, mode: .trash)
            .outcome
            .withoutSizes(of: [stopped == "/.." ? FileSystem.dirname(folder) : folder + stopped])
        let line = try #require(outcome.line(of: result, by: .app, at: self.now))
        #expect(line.kilobytes == kilobytes)
        #expect(line.atLeast == (kilobytes == nil))
    }

    @Test
    func `a delete counts what went, which isn't always what the scan measured`() async throws {
        _ = try await self.scanned()
        let link = { (path: String, to: String) in try FileManager.default.linkItem(atPath: path, toPath: to) }
        try link(self.cache("Sourcery/c"), self.cache("Sourcery/same"))
        self.mac.home.writeZeros(self.cache("Sourcery/other"), kilobytes: 64)
        self.mac.home.mkdir(self.cache("ms-playwright"))
        self.mac.home.mkdir(self.cache("org.carthage.CarthageKit"))
        self.mac.home.writeZeros(self.cache("JetBrains/Toolbox/backup/d"), kilobytes: 32)
        try link(self.cache("JetBrains/Toolbox/backup/d"), self.mac.home.outside("d"))
        let engine = try self.mac.engine(includeExtras: false)
        let result = try #require(await engine.scan().collected().result(.toolCaches))
        try #require(result.kilobytes == 64 + 96 + 32)

        // One grew, one shrank to a file with two links, one was empty, one
        // still is, and a link elsewhere keeps the only file of the last.
        self.mac.home.writeZeros(self.cache("CocoaPods/new"), kilobytes: 64)
        try FileManager.default.removeItem(atPath: self.cache("Sourcery/other"))
        self.mac.home.writeZeros(self.cache("ms-playwright/new"), kilobytes: 64)
        let went: KeyValuePairs<String, Int64?> = [
            "CocoaPods": 128,
            "Sourcery": 32,
            "ms-playwright": 64,
            "org.carthage.CarthageKit": 0,
            "backup": nil,
        ]
        for (folder, kilobytes) in went {
            let path = try #require(result.paths.first { FileSystem.basename($0) == folder })
            let outcome = await engine.clean([.folder(path)], of: result, mode: .delete).outcome
            let line = try #require(outcome.line(of: result, by: .app, at: self.now))
            #expect(line.kilobytes == kilobytes, "\(folder)")
            #expect(line.atLeast == (kilobytes == nil), "\(folder)")
        }
    }

    @Test
    func `a skipped folder doesn't count, and a scan that missed some says there may be more`() async throws {
        let (engine, scanned) = try await self.scanned()
        var result = scanned
        result.sizeKnown = false
        try FileManager.default.removeItem(atPath: self.cache("Sourcery"))
        self.mac.home.symlink(self.mac.home.outside("theirs"), at: self.cache("Sourcery"))
        self.mac.home.mkdir(self.mac.home.outside("theirs"))
        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.skipped.count == 1)
        let line = try #require(outcome.line(of: result, by: .tool, at: self.now))
        #expect(line.kilobytes == 64)
        #expect(line.atLeast)
        #expect(line.to == .trash)
        #expect(line.by == .tool)
    }

    @Test
    func `a folder nobody measured, or that couldn't be read, is unknown and never zero`() async throws {
        let (engine, scanned) = try await self.scanned()
        // As in a scan saved before each folder had its size.
        var old = scanned
        old.folderKilobytes = nil
        var unread = scanned
        unread.sizeKnown = false
        unread.folderKilobytes?[scanned.paths[1]] = 0
        for (result, path) in [(old, scanned.paths[0]), (unread, scanned.paths[1])] {
            let outcome = await engine.clean([.folder(path)], of: result, mode: .trash).outcome
            let line = try #require(outcome.line(of: result, by: .app, at: self.now))
            #expect(line.kilobytes == nil)
            #expect(line.atLeast)
            let back = await outcome.lines(for: engine.putBack(outcome), by: .app, at: self.now)
            #expect(back.map(\.change) == [nil])
        }
    }

    @Test
    func `Put Back takes what came back off the clean it was in, and only that`() async throws {
        let (engine, result) = try await self.scanned()
        let first = await engine.clean([.folder(result.paths[0])], of: result, mode: .trash)
        let second = await engine.clean([.folder(result.paths[1])], of: result, mode: .trash)
        let cleans = [first, second].compactMap { $0.outcome.line(of: result, by: .app, at: self.now) }
        #expect(cleans.map(\.change) == [64, 32])

        // CocoaPods makes its folder again, so only the other one can come back.
        let both = second.including(first)
        self.mac.home.mkdir(result.paths[0])
        let some = await engine.putBack(both.outcome)
        var lines = both.outcome.lines(for: some, by: .app, at: self.now)
        #expect(lines.map(\.change) == [-32])
        #expect(lines.map(\.counted) == [cleans[1].date])

        try FileManager.default.removeItem(atPath: result.paths[0])
        let left = try #require(both.left(after: some)).outcome
        lines += await left.lines(for: engine.putBack(left), by: .app, at: self.now)
        #expect(lines.map(\.change) == [-32, -64])
        #expect(lines.map(\.counted) == [cleans[1].date, cleans[0].date])
    }

    @Test(arguments: ["gone from the Trash", "another in the Trash", "another in its place"])
    func `a Put Back that brings nothing back takes nothing off`(why: String) async throws {
        let (engine, result) = try await self.scanned()
        let folder = result.paths[0]
        let outcome = await engine.clean([.folder(folder)], of: result, mode: .trash).outcome
        let trashed = try #require(outcome.removed.first?.trashed)
        if why != "another in its place" {
            try FileManager.default.moveItem(atPath: trashed, toPath: self.mac.home.path("Moved"))
        }
        if why != "gone from the Trash" {
            self.mac.home.mkdir(why == "another in its place" ? folder : trashed)
        }

        let putBack = await engine.putBack(outcome)
        #expect(putBack.failed == [folder])
        #expect(outcome.lines(for: putBack, by: .app, at: self.now).isEmpty)
    }

    @Test
    func `a project and then the rest of DerivedData add up to the whole`() async throws {
        let folder = self.mac.home.path(FakeHome.derivedData)
        self.mac.home.makeDerivedData("\(folder)/Atlas-abc", workspace: "/w/Atlas.xcodeproj", lastAccessed: nil)
        self.mac.home.writeZeros("\(folder)/ModuleCache.noindex/m", kilobytes: 64)
        let engine = try self.mac.engine(includeExtras: false)
        let result = try #require(await engine.scan().collected().result(.derivedData))
        let atlas = try ItemPart.folder(#require(result.derivedData?.projects.first).folder)

        let part = await engine.clean([atlas], of: result, mode: .trash).outcome
        #expect(part.line(of: result, by: .app, at: self.now)?.kilobytes == result.kilobytes(of: atlas))
        let left = result.removing([atlas])
        let rest = await engine.clean(left, mode: .trash)
        #expect(rest.line(of: left, by: .app, at: self.now)?.kilobytes == left.kilobytes)
    }

    @Test
    func `what comes back may be more too when the scan couldn't read it all, in one go or several`() async throws {
        let folder = self.mac.home.path(FakeHome.derivedData)
        let unreadable = "\(folder)/Locked"
        for name in ["ModuleCache.noindex", "Notes"] {
            self.mac.home.writeZeros("\(folder)/\(name)/m", kilobytes: 64)
        }
        self.mac.home.mkdir(unreadable)
        let mode = { try FileManager.default.setAttributes([.posixPermissions: $0], ofItemAtPath: unreadable) }
        try mode(0)
        let engine = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try #require(await engine.scan().collected().result(.derivedData))
        try #require(!result.sizeKnown && result.kilobytes == 128)

        let whole = await engine.clean(result, mode: .trash)
        var lines = await whole.lines(for: engine.putBack(whole), by: .app, at: self.now)
        #expect(lines.map(\.change) == [-128])

        // Another took the place of the first, which comes back only when tried again.
        let first = await engine.clean([.moduleCache], of: result, mode: .trash)
        let notes = try ItemPart.folder("\(#require(result.paths.first))/Notes")
        let second = await engine.clean([notes], of: result, mode: .trash)
        let both = second.including(first)
        self.mac.home.mkdir("\(folder)/ModuleCache.noindex")
        let some = await engine.putBack(both.outcome)
        lines += both.outcome.lines(for: some, by: .app, at: self.now)
        try FileManager.default.removeItem(atPath: "\(folder)/ModuleCache.noindex")
        let left = try #require(both.left(after: some)).outcome
        lines += await left.lines(for: engine.putBack(left), by: .app, at: self.now)
        try mode(0o755)
        #expect(lines.map(\.change) == [-128, -64, -64])
        #expect(lines.map(\.atLeast) == [true, true, true])
    }

    @Test(arguments: [Item.homebrew, .simulators])
    func `what a tool removes is for good, at the size the scan gave it, and nothing when it fails`(
        item: Item,
    ) async throws {
        let result = ItemResult(item: item, paths: [], kilobytes: 4, location: "")
        let went = try await self.mac.engine().clean(result, mode: .trash)
        let line = try #require(went.line(of: result, by: .app, at: self.now))
        #expect(line == CleanedLine(date: self.now, item: item, kilobytes: 4, to: .forGood, by: .app))

        self.mac.tools.brew.cleanupSucceeds = false
        self.mac.tools.simctl.deleteSucceeds = false
        let failed = try await self.mac.engine().clean(result, mode: .trash)
        #expect(failed.line(of: result, by: .app, at: self.now) == nil)
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `a build folder in a worktree counts what went, and nothing while it stays`(mode: CleanMode) async throws {
        let builds = WorktreeBuilds()
        let folder = builds.build(in: builds.worktree)
        builds.mac.home.writeZeros("\(folder)/debug/App.o", kilobytes: 64)
        let result = builds.result(of: folder)
        let line = { (clock: any WallClock, mounts: FakeMounts) in
            var dependencies = try builds.mac.engine(clock: clock).dependencies
            dependencies.mounts = mounts
            let config = try builds.mac.engine().config
            return try await Engine(config: config, dependencies: dependencies)
                .clean(result, mode: mode)
                .line(of: result, by: .app, at: self.now)
        }
        #expect(try await line(SystemClock(), FakeMounts()) == nil, "a build may be running in it")
        #expect(try await line(builds.later, FakeMounts("\(folder)/disk")) == nil, "another disk is in it")

        // One that stops halfway isn't tried again, and has no amount.
        if mode == .delete {
            let locked = "\(folder)/debug/App.o"
            try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: locked)
            let stopped = try await line(builds.later, FakeMounts())
            try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: locked)
            #expect(stopped?.atLeast == true && stopped?.kilobytes == nil)
        }

        let went = try #require(await line(builds.later, FakeMounts()))
        #expect(went.kilobytes == (mode == .trash ? result.kilobytes : 64))
        #expect(went.atLeast == false)
        #expect(went.to == (mode == .trash ? .trash : .forGood))
    }
}

/// When the fast walk can't finish, and FileManager goes on without counting.
extension CleanOutcomeRecordTests {
    @Test
    func `a delete that FileManager finishes took at least what was counted`() async throws {
        let (engine, result) = try await self.scanned()
        // A file that comes once the walk has listed the folder stops the walk.
        let late = Mutex<String?>(self.cache("CocoaPods/late"))
        let clean = await engine.clean([.folder(result.paths[0])], of: result, mode: .delete) { _ in
            if let late = late.withLock({ $0.take() }) {
                self.mac.home.writeZeros(late, kilobytes: 32)
            }
        }
        #expect(!self.mac.home.exists(result.paths[0]))
        let line = try #require(clean.outcome.line(of: result, by: .app, at: self.now))
        #expect(line.kilobytes == 64)
        #expect(line.atLeast)
    }

    @Test
    func `a delete only FileManager took some of has no amount, and one it took nothing of has no line`() async throws {
        let (engine, result) = try await self.scanned()
        // The walk can't open the parent, and FileManager only empties the folder.
        let parent = FileSystem.dirname(result.paths[0])
        try FileManager.default.setAttributes([.posixPermissions: 0o100], ofItemAtPath: parent)
        let some = await engine.clean([.folder(result.paths[0])], of: result, mode: .delete).outcome
        let nothing = await engine.clean([.folder(result.paths[0])], of: result, mode: .delete).outcome
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: parent)

        #expect(FileSystem.childNames(result.paths[0]).isEmpty)
        #expect(some.failed == [result.paths[0]] && nothing.failed == some.failed)
        let line = try #require(some.line(of: result, by: .app, at: self.now))
        #expect(line.kilobytes == nil)
        #expect(line.atLeast)
        #expect(nothing.line(of: result, by: .app, at: self.now) == nil)
    }

    @Test
    func `a delete that took only an empty folder in it is written down too`() async throws {
        let (engine, result) = try await self.scanned()
        let folder = result.paths[1]
        self.mac.home.mkdir("\(folder)/empty")
        let immutable = { try FileManager.default.setAttributes([.immutable: $0], ofItemAtPath: "\(folder)/c") }
        try immutable(true)
        let outcome = await engine.clean([.folder(folder)], of: result, mode: .delete).outcome
        try immutable(false)

        #expect(FileSystem.childNames(folder) == ["c"])
        #expect(outcome.stopped == [folder])
        let line = try #require(outcome.line(of: result, by: .app, at: self.now))
        #expect(line.kilobytes == nil && line.atLeast)
    }
}
