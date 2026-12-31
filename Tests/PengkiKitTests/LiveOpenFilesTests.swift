import Foundation
import Testing
@testable import PengkiKit

@Suite("Open files")
struct LiveOpenFilesTests {
    private let home = FakeHome()

    @Test
    func `a program with a file open in a folder is at work in it, until it closes it`() async throws {
        let root = try #require(FileSystem.physicalDirectory(self.home.home))
        let used = "\(root)/App/.build"
        let idle = "\(root)/App/.build-old"
        for folder in [used, idle] {
            self.home.fill("\(folder)/debug")
        }

        let file = try FileHandle(forReadingFrom: URL(fileURLWithPath: "\(used)/debug/file"))
        let programs = await LiveOpenFiles().programs(in: [used, idle])
        #expect(programs.keys.sorted() == [used], "and a longer name is another folder")
        #expect(programs[used].map { ProcessInfo.processInfo.processName.hasPrefix($0) } == true)

        try file.close()
        // A program another test starts holds a copy of the file for a moment,
        // until macOS closes what it doesn't inherit: look again.
        var stillAtWork = true
        for _ in 0..<50 where stillAtWork {
            stillAtWork = await !LiveOpenFiles().programs(in: [used, idle]).isEmpty
        }
        #expect(!stillAtWork)
    }
}
