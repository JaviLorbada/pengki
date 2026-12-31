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
}
