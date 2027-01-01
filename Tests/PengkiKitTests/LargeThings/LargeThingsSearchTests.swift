import Darwin
import Testing
@testable import PengkiKit

@Suite("Searching for what else is big")
struct LargeThingsSearchTests {
    private let home = FakeHome()

    /// A search of the fake home, with an empty Applications and Library
    /// beside it, for things of 100 KB or more.
    private func search() -> LargeThingsSearch {
        self.home.mkdir(self.home.outside("Applications"))
        self.home.mkdir(self.home.outside("Library"))
        return LargeThingsSearch(
            places: LargeThingsPlaces(
                home: self.home.home,
                applications: [self.home.outside("Applications")],
                library: self.home.outside("Library"),
            ),
            minimumKilobytes: 100,
            hasFullDiskAccess: true,
        )
    }

    private func paths(_ found: LargeThings?) -> [String] {
        (found?.things ?? []).map(\.path)
    }

    @Test
    func `big files, folders and apps of every place come in one list, the biggest first`() async throws {
        self.home.writeZeros(self.home.path("Movies/Trip.mov"), kilobytes: 300)
        self.home.writeZeros(self.home.outside("Applications/Atlas.app/Contents/MacOS/Atlas"), kilobytes: 200)
        self.home.writeZeros(self.home.outside("Library/Application Support/Kite/Sounds/a"), kilobytes: 400)
        self.home.writeZeros(self.home.path("Movies/Short.mov"), kilobytes: 40)

        let found = try #require(await self.search().find(besides: []))
        #expect(self.paths(found) == [
            self.home.outside("Library/Application Support/Kite"),
            self.home.path("Movies/Trip.mov"),
            self.home.outside("Applications/Atlas.app"),
        ])
        #expect(found.things.map(\.kind) == [.appData, .video, .app])
        #expect(found.missed.isEmpty)
    }

    @Test
    func `what Pengki lists already is in no row and no size`() async throws {
        let build = self.home.path("Code/Atlas/.build")
        self.home.writeZeros("\(build)/blob", kilobytes: 900)
        self.home.writeZeros(self.home.path("Code/Atlas/Pictures/a.png"), kilobytes: 150)

        let found = try #require(await self.search().find(besides: [build]))
        #expect(self.paths(found) == [self.home.path("Code/Atlas/Pictures/a.png")])
        #expect(try #require(found.things.first).kilobytes < 200)
    }

    @Test
    func `a home it can't look in is named, and the Trash is left out`() async throws {
        self.home.writeZeros(self.home.path(".Trash/Trip.mov"), kilobytes: 300)
        let found = try #require(await self.search().find(besides: []))
        #expect(found.things.isEmpty)
        #expect(found.missed.isEmpty)

        let nowhere = self.home.outside("Nowhere")
        let search = LargeThingsSearch(
            places: LargeThingsPlaces(home: nowhere, applications: [], library: self.home.outside("Library")),
            minimumKilobytes: 100,
            hasFullDiskAccess: true,
        )
        let missed = try #require(await search.find(besides: [])).missed
        #expect(missed == [MissedFolder(path: nowhere, reason: .refused)])
    }

    @Test
    func `a place inside another, or set twice, is looked in once`() {
        let places = LargeThingsPlaces(
            home: "/Users/someone",
            applications: ["/Apps/Utilities", "/Apps", "/Apps", "/Users/someone/Applications", "/Apps 2"],
            library: "/Apps/Library",
        )
        #expect(places.roots == ["/Users/someone", "/Apps", "/Apps 2"])
        #expect(places.isPlace("/Apps/Library"))
    }

    @Test
    func `a file with a name in two of the places counts once`() async {
        let search = self.search()
        let trip = self.home.path("Movies/Trip.mov")
        self.home.writeZeros(trip, kilobytes: 300)
        let linked = unsafe link(trip, self.home.outside("Library/Same.mov"))
        #expect(linked == 0)
        #expect(await self.paths(search.find(besides: [])) == [trip])
    }

    @Test
    func `a link to a folder isn't followed`() async throws {
        self.home.writeZeros(self.home.path("Movies/Trip.mov"), kilobytes: 300)
        self.home.symlink(self.home.path("Movies"), at: self.home.path("Shortcut"))
        let found = try #require(await self.search().find(besides: []))
        #expect(found.things.count == 1)
    }

    @Test
    func `a cancelled search says nothing`() async {
        let search = self.search()
        let task = Task {
            unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
            return await search.find(besides: [])
        }
        #expect(await task.value == nil)
    }
}
