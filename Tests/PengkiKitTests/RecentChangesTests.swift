import Foundation
import Synchronization
import System
import Testing
@testable import PengkiKit

@Suite("Changes in the last two hours")
struct RecentChangesTests {
    private let home = FakeHome()

    /// Who asks: a scan as it measures, or a clean in a walk of its own.
    enum Asking: CaseIterable {
        case scan
        case clean

        func findsChange(in folder: String, now: Date) async -> Bool {
            let search = RepositorySearch().forWorktree(now: now)
            switch self {
            case .scan:
                return await SizeMeasurer().measureOffPool(folder, search: search, progress: nil).recentChange != nil
            case .clean:
                return await search.reasonsToKeep(folder).hasChanged
            }
        }
    }

    @Test(arguments: Asking.allCases)
    func `a change counts at any depth, whatever date the file was given`(_ asking: Asking) async throws {
        let folder = self.home.fill(self.home.path(".build/debug/App.build"))
        let build = self.home.path(".build")
        let quiet = FolderClock(after: build).settled
        #expect(await !asking.findsChange(in: build, now: quiet))
        #expect(await asking.findsChange(in: build, now: FolderClock(after: build).almostSettled))

        try await Task.sleep(for: .milliseconds(20))
        // Written in place, so no folder's date changes, and dated as npm and tar do.
        let file = try FileHandle(forWritingTo: URL(fileURLWithPath: "\(folder)/file"))
        try file.write(contentsOf: Data("more\n".utf8))
        try file.close()
        self.home.setModified("\(folder)/file", Date(timeIntervalSince1970: 0))
        #expect(await asking.findsChange(in: build, now: quiet))
        #expect(await !asking.findsChange(in: build, now: FolderClock(after: build).settled))
    }

    @Test(arguments: Asking.allCases)
    func `moving the folder is no change in it`(_ asking: Asking) async throws {
        let folder = self.home.fill(self.home.path(".build"))
        let quiet = FolderClock(after: folder).settled
        try await Task.sleep(for: .milliseconds(20))

        let moved = self.home.path("elsewhere")
        try FileManager.default.moveItem(atPath: folder, toPath: moved)
        #expect(await !asking.findsChange(in: moved, now: quiet))
    }

    @Test
    func `something gone as the walk gets to it is a change, and the folder itself gone isn't one in it`() {
        let search = RepositorySearch().forWorktree(now: Date())
        func changed(_ level: Int) -> Bool {
            let entry = FileTree.Entry(
                path: "/build/x",
                name: "x",
                level: level,
                kind: .error,
                error: .noSuchFileOrDirectory,
            )
            var reasons = KeepReasons()
            return reasons.note(entry, in: "/build", search: search) && reasons.hasChanged
        }
        #expect(changed(1))
        #expect(!changed(0))
    }

    @Test
    func `a scan measures all of one that changed, says when it last did, and counts nothing meanwhile`() {
        let folder = self.home.path(".build")
        for name in ["a", "b", "c"] {
            self.home.writeZeros("\(folder)/\(name)", kilobytes: 64)
        }
        self.home.setModifiedThroughout(folder, Date(timeIntervalSince1970: 0))

        let counted = Mutex<[Int64]>([])
        let measured = SizeMeasurer(progressInterval: 1)
            .measure(folder, search: RepositorySearch().forWorktree(now: Date())) { bytes in
                counted.withLock { $0.append(bytes) }
            }
        #expect(measured.isKept)
        #expect(measured.kilobytes == SizeMeasurer().measure(folder).kilobytes)
        #expect(measured.recentChange == FolderClock(after: folder).lastWholeSecond)
        #expect(counted.withLock { $0.allSatisfy { $0 == 0 } })
    }
}
