import Foundation
import Testing
@testable import PengkiKit

@Suite("What can go to the Trash, and what has to stay")
struct LargeThingCheckTests {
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

    @Test
    func `your own folder, and an app's own store in Library, can go`() async {
        #expect(await self.engine.check(self.work()).canGo)
        for name in ["Library/Mail", "Pictures/Family.photoslibrary"] {
            self.mac.home.fill(self.path(name))
            #expect(await self.engine.check(self.thing(name, .library)).canGo)
        }
    }

    @Test(arguments: [
        ("", LargeThingProtection.place), ("Documents", .place), ("Library", .place), ("Library/Fonts", .place),
        ("Library/Photos", .place), ("Library/Photos/Libraries/Shared.photoslibrary", .place),
        ("Library/Developer", .place), ("Library/Developer/Xcode", .place),
        (".Trash", .trash), (".Trash/Trip", .trash), ("Work/Atlas/.git/objects", .history),
    ])
    func `your folders, Library's, the Trash and a repository's history can't be picked`(
        _ name: String,
        _ protection: LargeThingProtection,
    ) async {
        self.mac.home.fill(self.path(name))
        let folder = name.isEmpty ? self.engine.policy.homeReal : self.path(name)
        let thing = LargeThing(path: folder, kind: .folder, kilobytes: 1)
        let told = await self.engine.check(thing)
        #expect(told.protection == protection)
        #expect(!told.canGo)
    }

    @Test(arguments: ["Documents/", "Documents//", "Documents/.", "Documents/Trip/..", "documents", ".trash"])
    func `one of your folders stays, however its path is written`(_ name: String) async {
        self.mac.home.fill(self.path("Documents/Trip"))
        self.mac.home.fill(self.path(".Trash"))
        #expect(await self.engine.check(self.thing(name)).protection == .moved)
    }

    /// The search gives the paths. `mkdir` keeps an accent the way it is
    /// written, which FileManager doesn't.
    @Test(arguments: ["V\u{ED}deos", "Vi\u{301}deos"])
    func `one with accents that the search found can go, in a home written in another case`(
        _ name: String,
    ) async throws {
        let folder = self.path("Work/\(name)")
        self.mac.home.mkdir(self.path("Work"))
        #expect(unsafe mkdir(folder, 0o755) == 0)
        #expect(unsafe mkdir("\(folder)/\(name)", 0o755) == 0)
        for file in 1...6 {
            self.mac.home.writeZeros("\(folder)/\(name)/\(file)", kilobytes: 50)
        }
        var config = self.engine.config
        config.home = self.mac.home.outside("HOME")
        config.libraryDirectory = self.mac.home.outside("Library")
        config.largeThingKilobytes = 100
        let engine = try Engine(config: config, tools: self.mac.tools.tools)

        let found = try #require(await engine.largeThings(besides: [])?.things.first)
        #expect(found.path.bytesEqual("\(folder)/\(name)"))
        #expect(await engine.check(found).canGo)
    }

    @Test
    func `nothing of macOS's, and nothing behind a link can be picked`() async {
        let shared = self.mac.home.fill(self.mac.home.outside("Library/Audio/Kite"))
        for system in ["/", "/System", "/Library", "/Applications", "/Volumes", shared] {
            let folder = LargeThing(path: system, kind: .folder, kilobytes: 1)
            #expect(await self.engine.check(folder).protection == .system)
        }

        let trip = self.work()
        self.mac.home.symlink(trip.path, at: self.path("Work/Link"))
        self.mac.home.symlink(self.path("Work"), at: self.path("Alias"))
        #expect(await self.engine.check(self.thing("Work/Link")).protection == .moved)
        #expect(await self.engine.check(self.thing("Alias/Trip")).protection == .moved)
        #expect(await self.engine.check(self.thing("Work/Gone")).protection == .moved)
    }

    @Test
    func `one whose folder became a link while Pengki looked has to stay`() async throws {
        let trip = self.work()
        let work = self.path("Work")
        let elsewhere = self.path("Elsewhere")
        let tools = self.mac.tools
        tools.onOpenFiles = {
            try? FileManager.default.moveItem(atPath: work, toPath: elsewhere)
            try? FileManager.default.createSymbolicLink(atPath: work, withDestinationPath: elsewhere)
        }
        let engine = try Engine(config: self.engine.config, tools: tools.tools)
        #expect(await engine.check(trip).protection == .moved)
        #expect(FileSystem.exists("\(elsewhere)/Trip"))
    }

    @Test
    func `one that Pengki can't look at isn't said to be gone`() async {
        let trip = self.work()
        unsafe chmod(self.path("Work"), 0)
        #expect(await self.engine.check(trip).protection == .unseen)
        unsafe chmod(self.path("Work"), 0o755)
        #expect(await self.engine.check(trip).canGo)
    }

    @Test
    func `an app every account shares can go, also while it is open, but not one that needs an administrator`(
    ) async throws {
        let apps = self.mac.home.outside("Applications")
        self.mac.home.fill("\(apps)/Kite.app")
        self.mac.home.fill("\(apps)/Utilities/Atlas.app")
        let shared = try #require(FileSystem.physicalDirectory(apps))
        func engine(open: [String: [String]] = [:]) throws -> Engine {
            let tools = self.mac.tools
            tools.openFiles = open
            var config = self.engine.config
            config.applicationsDirectories = [apps]
            return try Engine(config: config, tools: tools.tools)
        }
        let kite = LargeThing(path: "\(shared)/Kite.app", kind: .app, kilobytes: 1)
        let open = try await engine(open: [kite.path: ["Kite"]]).check(kite)
        #expect(open.canGo)
        #expect(open.contents?.programs == ["Kite"], "for the question to say")
        let utilities = LargeThing(path: "\(shared)/Utilities", kind: .folder, kilobytes: 1)
        #expect(try await engine().check(utilities).protection == .system)

        unsafe chmod(kite.path, 0o555)
        #expect(try await engine().check(kite).protection == .administrator)
        unsafe chmod(kite.path, 0o755)
        #expect(try await engine().check(kite).contents?.programs == [])
    }

    @Test
    func `a stopped look says nothing, so nothing can go`() async {
        let thing = self.work()
        let engine = self.engine
        let task = Task {
            unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
            return await engine.check(thing)
        }
        let told = await task.value
        #expect(told.protection == nil)
        #expect(!told.canGo)
    }

    @Test
    func `one stopped while Pengki asks who has it open says nothing either`() async throws {
        let thing = self.work()
        let tools = self.mac.tools
        tools.onOpenFiles = {
            unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
        }
        let engine = try Engine(config: self.engine.config, tools: tools.tools)
        let told = await Task {
            await engine.check(thing)
        }.value
        #expect(told.protection == nil)
        #expect(!told.canGo)
    }
}
