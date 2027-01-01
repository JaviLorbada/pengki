import Darwin
import System
import Testing
@testable import PengkiKit

@Suite("Adding up the big folders")
struct SizedTreeTests {
    private let home = FakeHome()

    /// The tree of the fake home's folders and files of 100 KB or more.
    private func tree(besides excluded: Set<String> = [], avoidsGuarded: Bool = false) -> SizedTree {
        var tree = self.emptyTree(besides: excluded, avoidsGuarded: avoidsGuarded)
        FileTree().walk(self.home.home) { tree.visit($0) }
        return tree
    }

    private func emptyTree(besides excluded: Set<String> = [], avoidsGuarded: Bool = false) -> SizedTree {
        SizedTree(
            minimumKilobytes: 100,
            excluded: excluded,
            places: LargeThingsPlaces(home: self.home.home, applications: [], library: self.home.outside("Library")),
            avoidsGuarded: avoidsGuarded,
        )
    }

    private func names(in node: SizedNode?) -> [String] {
        (node?.children ?? []).map(\.name).sorted()
    }

    @Test
    func `small files are only in the size of the folder around them`() throws {
        self.home.writeZeros(self.home.path("Movies/Trip.mov"), kilobytes: 300)
        self.home.writeZeros(self.home.path("Movies/Short.mov"), kilobytes: 40)
        self.home.writeZeros(self.home.path("Notes/a.txt"), kilobytes: 20)

        let tree = self.tree()
        let root = try #require(tree.root)
        #expect(tree.hasEnded)
        #expect(self.names(in: root) == ["Movies"])
        let movies = try #require(root.children.first)
        #expect(self.names(in: movies) == ["Trip.mov"])
        #expect((340..<400).contains(movies.kilobytes))
        #expect((360..<440).contains(root.kilobytes))
        #expect(!root.leavesOut)
    }

    @Test
    func `what is left out is in no size, and the folders around it say so`() throws {
        let build = self.home.path("Code/Atlas/.build")
        self.home.writeZeros("\(build)/blob", kilobytes: 900)
        self.home.writeZeros(self.home.path("Code/Atlas/a.png"), kilobytes: 150)
        self.home.writeZeros(self.home.path("Movies/Trip.mov"), kilobytes: 150)

        let root = try #require(self.tree(besides: [build]).root)
        let folders = Dictionary(uniqueKeysWithValues: root.children.map { ($0.name, $0) })
        #expect(try #require(folders["Code"]).kilobytes < 200)
        #expect(folders["Code"]?.leavesOut == true)
        #expect(folders["Movies"]?.leavesOut == false)
        #expect(root.leavesOut)
    }

    /// One with mode 444 lists its files, but says nothing more about them.
    @Test(arguments: [0, 0o444])
    func `a folder it can't read is named once, never taken for empty`(mode: mode_t) {
        let closed = self.home.path("Movies/Closed")
        self.home.writeZeros("\(closed)/Trip.mov", kilobytes: 300)
        self.home.writeZeros("\(closed)/Short.mov", kilobytes: 300)
        self.home.writeZeros(self.home.path("Movies/Kite.mov"), kilobytes: 300)
        unsafe chmod(closed, mode)
        defer { unsafe chmod(closed, 0o755) }

        let tree = self.tree()
        #expect(tree.missed == [MissedFolder(path: closed, reason: .refused)])
        #expect(tree.root?.children.first?.leavesOut == true)
    }

    @Test
    func `a file gone since its folder was read leaves nothing out`() {
        var tree = self.emptyTree()
        #expect(tree.visit(self.folder("", stat())) == .proceed)
        let gone = FileTree.Entry(path: "/h/a", name: "a", level: 1, kind: .error, error: .noSuchFileOrDirectory)
        #expect(tree.visit(gone) == .proceed)
        #expect(tree.missed.isEmpty)
    }

    @Test
    func `it keeps out of what macOS guards when asked to, and names it`() {
        let guarded = ["Documents", "Library/Containers", "Pictures/Family.photoslibrary"].map(self.home.path)
        for folder in guarded {
            self.home.writeZeros("\(folder)/blob", kilobytes: 300)
        }

        let tree = self.tree(avoidsGuarded: true)
        #expect(tree.root == nil)
        #expect(tree.hasEnded)
        #expect(Set(tree.missed) == Set(guarded.map { MissedFolder(path: $0, reason: .wouldAsk) }))
        let whole = self.tree()
        #expect(whole.missed.isEmpty)
        #expect(self.names(in: whole.root) == ["Documents", "Library", "Pictures"])
    }

    @Test
    func `a file with two names counts once`() throws {
        let trip = self.home.path("Movies/Trip.mov")
        self.home.writeZeros(trip, kilobytes: 300)
        let linked = unsafe link(trip, self.home.path("Movies/Same.mov"))
        #expect(linked == 0)
        #expect(try #require(self.tree().root).kilobytes < 400)
    }

    @Test
    func `another disk, a folder only iCloud has and one macOS guards are never opened`() {
        var tree = self.emptyTree()
        var status = stat()
        status.st_dev = 1
        #expect(tree.visit(self.folder("", status)) == .proceed)
        #expect(tree.visit(self.folder("/Code", status)) == .proceed)
        status.st_flags = UInt32(SF_DATALESS)
        #expect(tree.visit(self.folder("/Cloud", status)) == .skipChildren)
        status.st_flags = 0
        status.st_dev = 2
        #expect(tree.visit(self.folder("/Disk", status)) == .skipChildren)

        var careful = self.emptyTree(avoidsGuarded: true)
        #expect(careful.visit(self.folder("", status)) == .proceed)
        #expect(careful.visit(self.folder("/Documents", status)) == .skipChildren)
    }

    private func folder(_ path: String, _ status: stat) -> FileTree.Entry {
        FileTree.Entry(
            path: self.home.home + path,
            name: FileSystem.basename(self.home.home + path),
            level: path.isEmpty ? 0 : 1,
            kind: .directory,
            status: status,
        )
    }
}
