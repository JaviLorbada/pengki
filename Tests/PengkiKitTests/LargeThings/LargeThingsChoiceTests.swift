import Testing
@testable import PengkiKit

@Suite("Which big folder is a row")
struct LargeThingsChoiceTests {
    private let choice = LargeThingsChoice(
        places: LargeThingsPlaces(home: "/Users/someone", applications: ["/Applications"], library: "/Library"),
    )

    /// A folder in the home with `small` KB of small files beside `children`.
    private func folder(_ path: String, small: Int64 = 0, _ children: [SizedNode] = []) -> SizedNode {
        SizedNode(
            path: "/Users/someone/\(path)",
            name: FileSystem.basename(path),
            isFolder: true,
            blocks: small * 2 + children.map(\.blocks).reduce(0, +),
            newest: 0,
            leavesOut: false,
            children: children,
        )
    }

    private func file(_ path: String, _ kilobytes: Int64) -> SizedNode {
        SizedNode(
            path: "/Users/someone/\(path)",
            name: FileSystem.basename(path),
            isFolder: false,
            blocks: kilobytes * 2,
            newest: 0,
            leavesOut: false,
            children: [],
        )
    }

    private func rows(_ node: SizedNode) -> [String] {
        self.choice.things(in: node).map { String($0.path.dropFirst("/Users/someone/".count)) }
    }

    @Test
    func `the deepest folder that explains the size is the row`() {
        let deep = self.folder("Games/Atlas/Data/Maps", small: 900)
        let games = self.folder(
            "Games",
            [self.folder("Games/Atlas", small: 50, [self.folder("Games/Atlas/Data", [deep])])],
        )
        #expect(self.rows(games) == ["Games/Atlas/Data/Maps"])
    }

    @Test
    func `a folder of many equal parts, or of small files, is one row`() {
        let clips = (0..<10).map { self.file("Movies/Trip/\($0).mov", 200) }
        #expect(self.rows(self.folder("Movies/Trip", clips)) == ["Movies/Trip"])
        let half = self.folder("Work/Atlas", small: 300, [self.file("Work/Atlas/a.mov", 300)])
        #expect(self.rows(half) == ["Work/Atlas"])
    }

    @Test
    func `a place is never a row, only the big things in it`() {
        let downloads = self.folder("Downloads", small: 500, [self.file("Downloads/Kite.dmg", 200)])
        let things = self.choice.things(in: downloads)
        #expect(things.map(\.kind) == [.diskImage])
        #expect(things.map(\.kilobytes) == [200])
        let library = self.folder("Library", small: 500, [self.folder("Library/Fonts", small: 200)])
        #expect(self.rows(library) == ["Library/Fonts"])
    }

    @Test(arguments: [("Library/Kite", "Library"), (".kite", ""), (".cache/kite", ".cache")])
    func `an app's data is one row, however deep it is`(_ app: String, _ place: String) {
        let builds = self.folder("\(app)/Accounts/7/Builds", [
            self.folder("\(app)/Accounts/7/Builds/Products", small: 500),
            self.folder("\(app)/Accounts/7/Builds/Packages", small: 400),
        ])
        let data = self.folder(app, [self.folder("\(app)/Accounts", [self.folder("\(app)/Accounts/7", [builds])])])
        let library = place.isEmpty ? data : self.folder(place, [data])
        let home = SizedNode(
            path: "/Users/someone",
            name: "someone",
            isFolder: true,
            blocks: library.blocks,
            newest: 0,
            leavesOut: false,
            children: [library],
        )
        #expect(self.rows(home) == [app])
    }

    @Test
    func `a folder a program named by a number gives its row to the one around it`() {
        let clip = "Movies/Clips/795E9F3F-EC77-4677-B4B3-6DE46DE1437F"
        let clips = self.folder("Movies/Clips", [self.folder(clip, [self.folder("\(clip)/Source", small: 900)])])
        #expect(self.rows(clips) == ["Movies/Clips"])
        let trips = self.folder("Movies/Trips", [self.folder("Movies/Trips/2026", small: 900)])
        #expect(self.rows(trips) == ["Movies/Trips/2026"])
    }

    @Test
    func `an app's data goes by its folder, and your own file by its name`() {
        let models = self.folder("Library/Application Support/Kite", [
            self.file("Library/Application Support/Kite/sha256-0a1b", 900),
        ])
        #expect(self.rows(self.folder("Library/Application Support", [models])) == ["Library/Application Support/Kite"])
        let machine = self.folder("Library/Application Support/Kite", [
            self.file("Library/Application Support/Kite/disk.qcow2", 900),
        ])
        #expect(self.rows(machine) == ["Library/Application Support/Kite/disk.qcow2"])
        #expect(self.rows(self.folder("Documents", [self.file("Documents/survey", 900)])) == ["Documents/survey"])
    }

    @Test(arguments: ["Pictures/Family.photoslibrary", "Library/Mail", "Movies/Trip.fcpbundle", "Work/Atlas"])
    func `a library, Mail and a repository are one row, whatever is in them`(_ path: String) {
        let inside = self.folder("\(path)/\(path == "Work/Atlas" ? ".git" : "originals")", small: 900)
        #expect(self.rows(self.folder(path, [inside])) == [path])
    }

    @Test
    func `no row is inside another, and their sizes never pass the folder's`() {
        let trip = self.folder("Movies/Trip", small: 10, [
            self.file("Movies/Trip/a.mov", 700),
            self.folder("Movies/Trip/Extras", small: 200),
        ])
        let movies = self.folder("Movies", small: 150, [trip])
        let things = self.choice.things(in: movies)
        #expect(things.map(\.kilobytes).reduce(0, +) <= movies.kilobytes)
        #expect(self.rows(movies) == ["Movies/Trip/a.mov", "Movies/Trip/Extras"])
    }

    @Test
    func `what an app keeps is told from your own folders, in the cloud too`() {
        let kinds = [
            "Library/Containers/com.example.kite": LargeThingKind.appData, ".kite": .appData, "Work/Kite": .folder,
            "Library/CloudStorage/Dropbox/Trip": .folder, "Library/Mobile Documents/com~apple~CloudDocs/Trip": .folder,
            "Library/Mobile Documents/iCloud~com~example~kite": .appData,
        ]
        for (path, kind) in kinds {
            #expect(self.choice.things(in: self.folder(path, small: 900)).map(\.kind) == [kind], "\(path)")
        }
        let dropbox = self.folder("Library/CloudStorage/Dropbox", [
            self.folder("Library/CloudStorage/Dropbox/Trip", small: 900),
        ])
        #expect(self.rows(self.folder("Library/CloudStorage", [dropbox])) == ["Library/CloudStorage/Dropbox/Trip"])
    }
}
