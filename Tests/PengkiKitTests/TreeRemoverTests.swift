import Darwin
import Foundation
import Synchronization
import System
import Testing
@testable import PengkiKit

@Suite("Deleting a folder")
struct TreeRemoverTests {
    /// What `du` counts for the files under `path`, in bytes: their
    /// allocated blocks, which the removal reports as it goes.
    private func allocatedBytes(under path: String) -> Int64 {
        var bytes: Int64 = 0
        FileTree().walk(path) { entry in
            if entry.kind == .other, let status = entry.status {
                bytes += Int64(status.st_blocks) * 512
            }
            return .proceed
        }
        return bytes
    }

    /// Removes `tree`, and returns the bytes it said went.
    private func reportedBytes(removing tree: String) throws -> Int64 {
        let reported = Mutex<Int64>(0)
        try TreeRemover().remove(tree) { bytes in reported.withLock { $0 = max($0, bytes) } }
        return reported.withLock { $0 }
    }

    @Test
    func `removes nested folders, hidden files and a folder of more files than one thread takes`() throws {
        let home = FakeHome()
        let tree = home.outside("DerivedData")
        home.writeZeros("\(tree)/Project-abc/Build/Intermediates.noindex/App.build/File.o", kilobytes: 64)
        home.write("\(tree)/.hidden", "x")
        home.mkdir("\(tree)/Empty/Inside")
        // Three threads' worth of files in one folder, like the compilation cache.
        for index in 0..<1300 {
            home.write("\(tree)/CompilationCache.noindex/generic/v1.1/\(index)", "blob \(index)")
        }
        let expected = self.allocatedBytes(under: tree)

        let reported = try self.reportedBytes(removing: tree)
        #expect(!home.exists(tree))
        #expect(home.exists(home.outside("")), "the folder above stays")
        #expect(reported == expected)
    }

    @Test(arguments: [
        (["cache/a", "cache/b"], 32),
        (["cache/one/a", "cache/two/b"], 32),
        // The link outside keeps the file on disk.
        (["cache/a", "kept/b"], 0),
    ] as [([String], Int64)])
    func `a file with several hard links counts once, with the last of them`(links: [String], freed: Int64) throws {
        let home = FakeHome()
        let first = home.outside(links[0])
        home.writeZeros(first, kilobytes: 32)
        for link in links.dropFirst() {
            home.mkdir(FileSystem.dirname(home.outside(link)))
            try FileManager.default.linkItem(atPath: first, toPath: home.outside(link))
        }

        let reported = try self.reportedBytes(removing: home.outside("cache"))
        #expect(!home.exists(home.outside("cache")))
        #expect(reported == freed * 1024)
    }

    @Test
    func `hard links that go from several threads at once still count once a file`() throws {
        let home = FakeHome()
        let tree = home.outside("cache")
        // More folders than threads, each with a link to every file, so some
        // are listed while others are going.
        let folders = (0..<12).map { "\(tree)/\($0)" }
        folders.forEach { home.mkdir($0) }
        for file in 0..<100 {
            home.writeZeros("\(folders[0])/\(file)", kilobytes: 4)
            for folder in folders.dropFirst() {
                try FileManager.default.linkItem(atPath: "\(folders[0])/\(file)", toPath: "\(folder)/\(file)")
            }
        }

        #expect(try self.reportedBytes(removing: tree) == 100 * 4 * 1024)
    }

    @Test
    func `removes a symlink inside without following it`() throws {
        let home = FakeHome()
        let tree = home.outside("cache")
        let target = home.fill(home.outside("elsewhere"))
        home.fill("\(tree)/real")
        home.symlink(target, at: "\(tree)/real/to-folder")
        home.symlink("\(target)/file", at: "\(tree)/to-file")

        try TreeRemover().remove(tree)
        #expect(!home.exists(tree))
        #expect(home.isFile("\(target)/file"))
    }

    @Test
    func `a folder that is itself a symlink goes as a link, and what it points to stays`() throws {
        let home = FakeHome()
        let target = home.fill(home.outside("elsewhere"))
        let link = home.outside("link")
        home.symlink(target, at: link)

        try TreeRemover().remove(link)
        #expect(!home.exists(link))
        #expect(home.isFile("\(target)/file"))
    }

    @Test
    func `a file goes too, and counts`() throws {
        let home = FakeHome()
        let file = home.outside("file")
        home.writeZeros(file, kilobytes: 32)

        #expect(try self.reportedBytes(removing: file) == 32 * 1024)
        #expect(!home.exists(file))
    }

    @Test
    func `says why when it can't remove everything, and leaves the rest`() {
        let home = FakeHome()
        let tree = home.outside("cache")
        home.fill("\(tree)/open")
        let locked = home.fill("\(tree)/locked")
        unsafe chmod(locked, 0o555)
        defer { unsafe chmod(locked, 0o755) }

        #expect(throws: Errno.permissionDenied) { try TreeRemover().remove(tree) }
        #expect(home.isFile("\(locked)/file"))
        #expect(!home.exists("\(tree)/open"))
        // FileManager can't either; the walk's errno says why.
        #expect(throws: Errno.permissionDenied) { try LiveFileSystem().remove(tree) { _ in } }
    }

    @Test
    func `only the original script's name empties a mounted disk`() {
        let files = [CommandName.product, .original].map { name in
            Dependencies.live(environment: [:], command: name).files as? LiveFileSystem
        }
        #expect(files.map { $0?.emptiesMountedDisks } == [false, true])
    }

    @Test
    func `the remover doesn't go into another disk, and says so whatever else failed`() throws {
        let home = FakeHome()
        let tree = home.outside("build")
        home.fill("\(tree)/own")
        home.fill("\(tree)/mnt/folder")
        // Stands in for a disk mounted at `mnt`.
        let device: @Sendable (Int32) -> dev_t = { directory in
            var path = [CChar](repeating: 0, count: Int(PATH_MAX))
            _ = unsafe fcntl(directory, F_GETPATH, &path)
            return String(decoding: path.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
                .contains("/mnt")
                ? 2
                : 1
        }

        #expect(throws: Errno.improperLink) { try TreeRemover(device: device).remove(tree) }
        #expect(home.isFile("\(tree)/mnt/folder/file"))
        #expect(!home.exists("\(tree)/own"))
        #expect(Errno.improperLink.explanation == "another disk is mounted in it")

        // As the script's `rm -rf` does, under its name.
        try TreeRemover(emptiesMountedDisks: true, device: device).remove(tree)
        #expect(!home.exists(tree))
    }

    @Test
    func `a folder whose disk can't be told stays, with that error and not another disk's`() throws {
        let home = FakeHome()
        let tree = home.outside("build")
        home.fill("\(tree)/own")
        let top = try #require(FileID(tree))
        #expect(throws: Errno.ioError) {
            try TreeRemover(device: { _ throws(Errno) in throw .ioError }).remove(tree)
        }
        #expect(home.isFile("\(tree)/own/file"))

        // Only the folders in it can't be told, after its own file couldn't go.
        home.touch("\(tree)/kept")
        unsafe chmod(tree, 0o555)
        defer { unsafe chmod(tree, 0o755) }
        let remover = TreeRemover(device: { directory throws(Errno) in
            guard FileID(".", in: directory) == top else {
                throw .ioError
            }

            return 1
        })
        #expect(throws: Errno.permissionDenied) { try remover.remove(tree) }
        #expect(home.isFile("\(tree)/own/file"))
    }

    @Test
    func `cleaning reports the bytes deleted across an item's folders, never going back`() async throws {
        let mac = FakeMac()
        let home = mac.home
        home.writeZeros(home.path("Library/Caches/CocoaPods/a"), kilobytes: 256)
        home.writeZeros(home.path("Library/Caches/Sourcery/b"), kilobytes: 128)
        let expected = self.allocatedBytes(under: home.path("Library/Caches"))
        let engine = try mac.engine()
        let result = try #require(await engine.scan().collected().result(.toolCaches))
        let reports = Mutex<[DeleteProgress]>([])

        let outcome = await engine.clean(result, mode: .delete) { progress in
            reports.withLock { $0.append(progress) }
        }
        #expect(outcome.removed.count == 2)
        let seen = reports.withLock { $0.map(\.removedBytes) }
        #expect(seen.last == expected)
        #expect(seen == reports.withLock { $0.map(\.countedBytes) }, "the item's size had them all")
        #expect(seen == seen.sorted())
    }
}
