import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Kept folder copy")
struct KeptFolderCopyTests {
    private func reason(_ folder: KeptFolder) -> String {
        folder.reason { $0.replacing("/Users/someone", with: "~") }
    }

    @Test
    func `a kept folder says where its repository sits, or that it is one`() {
        let folder = "/Users/someone/Developer/dashboard/node_modules"
        #expect(self.reason(KeptFolder(path: folder, repository: "\(folder)/chart-kit", kilobytes: 2048))
            == "Holds a git repository, chart-kit")
        let own = KeptFolder(path: folder, repository: folder, kilobytes: 2048)
        #expect(self.reason(own) == "Is a git repository")
        #expect(own.keptBecause(tilde: \.self) == "is a git repository")
    }

    @Test(arguments: [
        (["/Users/someone/Fix"], "Has the commits of a git worktree, ~/Fix"),
        (["/Users/someone/Again", "/Users/someone/Fix"], "Has the commits of 2 git worktrees, ~/Again and ~/Fix"),
        ([], "Couldn't be read whole, and may have a git worktree's commits"),
    ])
    func `a cache says whose commits it has, and where each worktree is`(worktrees: [String], reason: String) {
        let cache = "/Users/someone/Library/Caches/org.swift.swiftpm"
        let clone = "\(cache)/repositories/parser-1a2b3c"
        #expect(self.reason(KeptFolder(path: cache, repository: clone, kilobytes: 8, worktrees: worktrees)) == reason)
        let unread = KeptFolder(path: cache, repository: clone, kilobytes: 8, worktrees: worktrees, unread: [cache])
        #expect(self.reason(unread)
            == (worktrees.isEmpty ? reason : "\(reason), and may have more, since it couldn't be read whole"))
    }
}
