import Darwin
import Testing
@testable import PengkiKit

@Suite("Looking through one big thing")
struct LargeThingLookTests {
    /// A folder on one disk with one entry on `inside`.
    private struct TwoDisks: FolderWalking {
        let inside: dev_t

        func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
            var status = stat()
            status.st_dev = 1
            status.st_blocks = 2
            var other = status
            other.st_dev = self.inside
            other.st_blocks = 2000
            other.st_ino = 7
            for (name, kind, status) in [
                ("", FileTree.Kind.directory, status), ("/Disk", .other, other), ("", .directoryPost, status),
            ] {
                _ = visit(FileTree.Entry(
                    path: root + name,
                    name: FileSystem.basename(root + name),
                    level: name.isEmpty ? 0 : 1,
                    kind: kind,
                    status: status,
                ))
            }
        }
    }

    @Test(arguments: [(dev_t(1), false, Int64(1001)), (2, true, 1)])
    func `another disk mounted in it is told, and isn't in its size`(
        _ inside: dev_t,
        _ holdsOtherDisk: Bool,
        _ kilobytes: Int64,
    ) async throws {
        let seen = try #require(await LargeThingLook(walker: TwoDisks(inside: inside)).look(through: "/Work/Trip"))
        #expect(seen.holdsOtherDisk == holdsOtherDisk)
        #expect(seen.contents.kilobytes == kilobytes)
        #expect(seen.contents.isComplete)
    }

    @Test
    func `all of it counts, and the repositories and Xcode archives in it are named`() async throws {
        let home = FakeHome()
        let trip = home.path("Work/Trip")
        home.writeZeros("\(trip)/.build/blob", kilobytes: 300)
        for folder in [".git", "Notes/.git", "build/App.xcarchive/dSYMs/Kit.xcarchive", "build/Kite.xcarchive"] {
            home.mkdir("\(trip)/\(folder)")
        }

        let contents = try #require(await LargeThingLook().look(through: trip)).contents
        #expect(contents.kilobytes >= 300)
        #expect(contents.isRepository)
        #expect(contents.repositories == ["Notes"])
        #expect(!contents.isArchive)
        #expect(
            contents.archives == ["build/App.xcarchive", "build/Kite.xcarchive"],
            "one inside another is part of it",
        )
        #expect(contents.isComplete)
    }

    @Test(arguments: [("Old.xcarchive", true), ("Old.xcarchive/dSYMs", true), ("Old", false)])
    func `an Xcode archive, or a part of one, says so`(_ name: String, _ isArchive: Bool) async throws {
        let home = FakeHome()
        let path = home.fill(home.path("Work/\(name)"))
        let contents = try #require(await LargeThingLook().look(through: path)).contents
        #expect(contents.isArchive == isArchive)
        #expect(contents.archives.isEmpty)
        #expect(!contents.isRepository)
    }

    @Test
    func `a folder it can't read in it is told, with what it did see`() async throws {
        let home = FakeHome()
        let trip = home.path("Work/Trip")
        home.mkdir("\(trip)/Notes/.git")
        home.mkdir("\(trip)/Closed")
        unsafe chmod("\(trip)/Closed", 0)
        defer { unsafe chmod("\(trip)/Closed", 0o755) }

        let contents = try #require(await LargeThingLook().look(through: trip)).contents
        #expect(!contents.isComplete)
        #expect(contents.repositories == ["Notes"])
    }

    @Test
    func `a repository whose history it can't read is named once`() async throws {
        let home = FakeHome()
        let trip = home.path("Work/Trip")
        home.mkdir("\(trip)/Notes/.git")
        unsafe chmod("\(trip)/Notes/.git", 0)
        defer { unsafe chmod("\(trip)/Notes/.git", 0o755) }

        let contents = try #require(await LargeThingLook().look(through: trip)).contents
        #expect(contents.repositories == ["Notes"])
        #expect(!contents.isComplete)
    }

    @Test
    func `a stopped look says nothing`() async {
        let home = FakeHome()
        let trip = home.fill(home.path("Work/Trip"))
        let task = Task {
            unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
            return await LargeThingLook().look(through: trip)?.contents
        }
        #expect(await task.value == nil)
    }

    @Test
    func `a walk that couldn't start isn't taken for an empty folder`() async throws {
        let home = FakeHome()
        let seen = try #require(await LargeThingLook().look(through: home.path("Nowhere")))
        #expect(!seen.contents.isComplete)
    }
}
