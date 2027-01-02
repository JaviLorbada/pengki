import Foundation
import Testing
@testable import PengkiKit

@Suite("Moving one big thing to the Trash")
struct LargeThingRemovalTests {
    private let mac = FakeMac()
    private let engine: Engine

    init() throws {
        self.engine = try self.mac.engine(includeExtras: false)
    }

    /// `path` in the resolved home, as a search gives it.
    private func path(_ relative: String) -> String {
        "\(self.engine.policy.homeReal)/\(relative)"
    }

    private func thing(_ relative: String, _ kind: LargeThingKind = .folder) -> LargeThing {
        LargeThing(path: self.path(relative), kind: kind, kilobytes: 1)
    }

    /// A folder of the home's Work with a file in it.
    private func work(_ name: String = "Trip") -> LargeThing {
        self.mac.home.fill(self.path("Work/\(name)"))
        return self.thing("Work/\(name)")
    }

    /// What Pengki found right before, when the thing stayed to be asked about again.
    private func asksAgain(_ thing: LargeThing, _ removal: LargeThingRemoval) throws -> LargeThingCheck {
        guard case let .changed(now, _) = removal else {
            Issue.record("\(removal)")
            throw CancellationError()
        }

        #expect(FileSystem.exists(thing.path))
        return now
    }

    private func went(_ thing: LargeThing, _ removal: LargeThingRemoval) throws -> CleanOutcome.Removed {
        guard case let .moved(removed) = removal else {
            Issue.record("\(removal)")
            throw CancellationError()
        }

        #expect(removed.original == thing.path)
        #expect(!FileSystem.exists(thing.path))
        return removed
    }

    @Test(arguments: ["Movies/Trip.mov", "Work/Trip"])
    func `only the one picked goes, and Put Back returns it`(_ name: String) async throws {
        let thing = self.thing(name)
        if name.hasSuffix(".mov") {
            self.mac.home.write(thing.path, "film")
        } else {
            self.mac.home.fill(thing.path)
        }
        let beside = self.mac.home.fill(self.path("Work/Atlas"))

        let told = await self.engine.check(thing)
        #expect(told.canGo)
        #expect(told.contents?.isRepository == false)
        #expect(told.contents?.repositories == [])
        let removed = try await self.went(thing, self.engine.moveToTrash(thing, told: told))
        #expect(FileSystem.exists(beside))

        #expect(await self.engine.putBack(moved: removed) == PutBackOutcome(restored: [thing.path]))
        #expect(FileSystem.exists(thing.path))
    }

    @Test(arguments: ["Kite.app", "Utilities/Kite.app"])
    func `an app every account shares goes, and Put Back returns it`(_ name: String) async throws {
        let apps = self.mac.home.outside("Applications")
        self.mac.home.fill("\(apps)/\(name)")
        var config = self.engine.config
        config.applicationsDirectories = [apps]
        let engine = try Engine(config: config, tools: self.mac.tools.tools)
        let path = try "\(#require(FileSystem.physicalDirectory(apps)))/\(name)"
        let kite = LargeThing(path: path, kind: .app, kilobytes: 1)

        let removed = try await self.went(kite, engine.moveToTrash(kite, told: engine.check(kite)))
        #expect(await engine.putBack(moved: removed) == PutBackOutcome(restored: [path]))
        #expect(FileSystem.exists(path))
    }

    @Test
    func `one that grew a lot since the question comes back, to ask again`() async throws {
        let thing = self.work()
        let told = await self.engine.check(thing)
        self.mac.home.writeZeros("\(thing.path)/more", kilobytes: 50)
        _ = try await self.went(thing, self.engine.moveToTrash(thing, told: told))

        let other = self.work("Other")
        let small = await self.engine.check(other)
        self.mac.home.writeZeros("\(other.path)/more", kilobytes: 101_000)
        _ = try await self.asksAgain(other, self.engine.moveToTrash(other, told: small))
    }

    @Test
    func `the question tells of all that goes, and it goes`() async throws {
        let thing = self.work()
        self.mac.home.writeZeros("\(thing.path)/.build/blob", kilobytes: 300)
        self.mac.home.mkdir("\(thing.path)/.git")
        self.mac.home.mkdir("\(thing.path)/Notes/.git")
        self.mac.home.mkdir("\(thing.path)/build/App.xcarchive/dSYMs/Kit.xcarchive")
        self.mac.home.mkdir("\(thing.path)/build/Kite.xcarchive")
        let told = await self.engine.check(thing)
        let contents = try #require(told.contents)
        #expect(contents.kilobytes >= 300, "also what the list has elsewhere")
        #expect(contents.isRepository)
        #expect(contents.repositories == ["Notes"])
        #expect(contents.archives == ["build/App.xcarchive", "build/Kite.xcarchive"])
        #expect(!contents.isArchive)
        #expect(contents.isComplete)
        _ = try await self.went(thing, self.engine.moveToTrash(thing, told: told))
    }

    @Test(arguments: ["Library/Developer/Xcode/Archives", "Work/Old.xcarchive"])
    func `Xcode Archives go when the question named them`(_ name: String) async throws {
        let isOne = name.hasSuffix(".xcarchive")
        self.mac.home.fill(self.path(isOne ? name : "\(name)/2026-12-01/App.xcarchive"))
        let thing = self.thing(name)
        let told = await self.engine.check(thing)
        #expect(told.contents?.isArchive == isOne)
        #expect(told.contents?.archives == (isOne ? [] : ["2026-12-01/App.xcarchive"]))
        _ = try await self.went(thing, self.engine.moveToTrash(thing, told: told))
    }

    @Test
    func `one it can't look all through goes, when the question said so`() async throws {
        let thing = self.work()
        self.mac.home.mkdir("\(thing.path)/Notes/.git")
        self.mac.home.mkdir("\(thing.path)/Closed")
        unsafe chmod("\(thing.path)/Closed", 0)
        let told = await self.engine.check(thing)
        #expect(told.contents?.isComplete == false)
        #expect(told.contents?.repositories == ["Notes"], "what it did see")
        let removed = try await self.went(thing, self.engine.moveToTrash(thing, told: told))
        let trashed = try #require(removed.trashed)
        unsafe chmod("\(trashed)/Closed", 0o755)
    }

    @Test
    func `one it can't look in at all goes too, without a number for its size`() async throws {
        let thing = self.work()
        unsafe chmod(thing.path, 0o300)
        let told = await self.engine.check(thing)
        let removed = try await self.went(thing, self.engine.moveToTrash(thing, told: told))
        let trashed = try #require(removed.trashed)
        unsafe chmod(trashed, 0o755)
        #expect(removed.kilobytes == nil)
        #expect(removed.atLeast)
    }

    @Test(arguments: ["Notes/.git", ".git", "build/App.xcarchive"])
    func `what turned up since the question comes back, to ask again`(_ name: String) async throws {
        let thing = self.work()
        let told = await self.engine.check(thing)
        self.mac.home.mkdir("\(thing.path)/\(name)")
        let now = try await self.asksAgain(thing, self.engine.moveToTrash(thing, told: told))
        let contents = try #require(now.contents)
        #expect(contents.isRepository == (name == ".git"))
        #expect(contents.repositories == (name == "Notes/.git" ? ["Notes"] : []))
        #expect(contents.archives == (name == "build/App.xcarchive" ? [name] : []))
        _ = try await self.went(thing, self.engine.moveToTrash(thing, told: now))
    }

    @Test
    func `a part that closed since the question comes back too, and less in it is no news`() async throws {
        let thing = self.work()
        self.mac.home.mkdir("\(thing.path)/Notes/.git")
        self.mac.home.mkdir("\(thing.path)/Closed")
        let told = await self.engine.check(thing)
        unsafe chmod("\(thing.path)/Closed", 0)
        let now = try await self.asksAgain(thing, self.engine.moveToTrash(thing, told: told))
        #expect(now.contents?.isComplete == false)

        unsafe chmod("\(thing.path)/Closed", 0o755)
        try FileManager.default.removeItem(atPath: "\(thing.path)/Notes")
        _ = try await self.went(thing, self.engine.moveToTrash(thing, told: told))
    }

    @Test
    func `another folder in its place stays, to ask about that one`() async throws {
        let thing = self.work()
        let told = await self.engine.check(thing)
        try FileManager.default.moveItem(atPath: thing.path, toPath: self.path("Work/Moved"))
        self.mac.home.fill(thing.path)
        let now = try await self.asksAgain(thing, self.engine.moveToTrash(thing, told: told))
        #expect(now.canGo)
        #expect(now != told)
    }

    @Test
    func `one that is gone, or never asked about, takes nothing`() async throws {
        let thing = self.work()
        let told = await self.engine.check(thing)
        let unasked = await self.engine.check(self.thing("Documents"))
        _ = try await self.asksAgain(thing, self.engine.moveToTrash(thing, told: unasked))
        try FileManager.default.removeItem(atPath: thing.path)
        guard case .stayed = await self.engine.moveToTrash(thing, told: told) else {
            Issue.record("something went")
            return
        }
    }

    @Test
    func `one that something opened since the question comes back, and goes once the question named it`() async throws {
        let thing = self.work()
        let told = await self.engine.check(thing)
        let tools = self.mac.tools
        tools.openFiles = [thing.path: ["Kite"]]
        let engine = try Engine(config: self.engine.config, tools: tools.tools)
        let now = try await self.asksAgain(thing, engine.moveToTrash(thing, told: told))
        #expect(now.contents?.programs == ["Kite"])
        _ = try await self.went(thing, engine.moveToTrash(thing, told: now))
    }
}
