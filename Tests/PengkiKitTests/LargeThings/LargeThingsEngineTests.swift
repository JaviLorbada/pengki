import Darwin
import Testing
@testable import PengkiKit

@Suite("What else is big, with and without Full Disk Access")
struct LargeThingsEngineTests {
    private let mac = FakeMac()

    @Test
    func `it looks in Documents once macOS allows it, and says so until then`() async throws {
        let library = self.mac.home.outside("Library")
        self.mac.home.mkdir(library)
        var config = try self.mac.engine(includeExtras: false).config
        config.libraryDirectory = library
        config.largeThingKilobytes = 100
        let engine = try Engine(config: config, tools: self.mac.tools.tools)
        self.mac.home.writeZeros(self.mac.home.path("Documents/Trip.mov"), kilobytes: 300)
        let documents = "\(engine.policy.homeReal)/Documents"

        let before = try #require(await engine.largeThings(besides: []))
        #expect(before.things.isEmpty)
        #expect(before.missed.contains(MissedFolder(path: documents, reason: .wouldAsk)))

        // The file that only Full Disk Access opens.
        self.mac.home.write("\(library)/Application Support/com.apple.TCC/TCC.db", "")
        let after = try #require(await engine.largeThings(besides: []))
        #expect(after.things.map(\.path) == ["\(documents)/Trip.mov"])
        #expect(after.missed.isEmpty)
        #expect(try #require(await engine.largeThings(besides: [documents])).things.isEmpty)
    }

    /// The home's own is named by the walk of the home already.
    @Test(arguments: [0, 0o444])
    func `a closed applications folder is named once, and one that isn't there never`(mode: mode_t) async throws {
        let home = self.mac.home
        let closed = [home.outside("Shared"), home.path("Applications")]
        var config = try self.mac.engine(includeExtras: false).config
        config.libraryDirectory = home.outside("Library")
        config.applicationsDirectories = closed + closed + [home.outside("Nowhere")]
        for folder in [home.outside("Library"), "\(closed[0])/Atlas.app", "\(closed[1])/Kite.app"] {
            home.mkdir(folder)
        }
        let engine = try Engine(config: config, tools: self.mac.tools.tools)
        closed.forEach { unsafe chmod($0, mode) }
        defer { closed.forEach { unsafe chmod($0, 0o755) } }

        let missed = try #require(await engine.largeThings(besides: [])).missed.map(\.path)
        #expect(missed.sorted() == ["\(engine.policy.homeReal)/Applications", "/private\(closed[0])"].sorted())
    }

    @Test
    func `an applications folder set with a tilde is found, and named when it is closed`() async throws {
        let home = self.mac.home
        let shared = home.outside("Shared")
        home.writeZeros("\(shared)/Kite.app/Contents/MacOS/Kite", kilobytes: 300)
        home.symlink(shared, at: home.path("Applications"))
        home.mkdir(home.outside("Library"))
        var config = try self.mac.engine(includeExtras: false).config
        config.libraryDirectory = home.outside("Library")
        config.applicationsDirectories = ["~/Applications"]
        config.largeThingKilobytes = 100
        let engine = try Engine(config: config, tools: self.mac.tools.tools)
        #expect(await engine.largeThings(besides: [])?.things.map(\.path) == ["/private\(shared)/Kite.app"])

        unsafe chmod(shared, 0)
        defer { unsafe chmod(shared, 0o755) }
        let missed = await engine.largeThings(besides: [])?.missed.map(\.path)
        #expect(missed == ["\(engine.policy.homeReal)/Applications"])
    }
}
