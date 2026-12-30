import Testing
@testable import PengkiKit

/// A git too old for `worktree list -z` prints a line break in a worktree's name
/// as it is, so its list reads as if the worktree were the folder with the
/// name's first line.
@Suite("Folders mistaken for a worktree")
struct WorktreeMistakenFolderTests {
    enum Mistaken: CaseIterable {
        case outsideRepositories
        case inTheRepository
        case anotherRepository
        case anothersWorktree
    }

    private let mac = FakeMac()
    private let fixture: WorktreeFixture

    init() {
        self.fixture = WorktreeFixture(self.mac.home)
    }

    /// The folder `new`, with a file in it, beside the worktree `new⏎line`.
    private func folder(_ mistaken: Mistaken) -> String {
        let home = self.mac.home
        let parent = mistaken == .inTheRepository ? "\(self.fixture.repository)/.tool" : home.path(".tool")
        let folder = "\(parent)/new"
        self.fixture.add("\(folder)\nline", branch: "task")
        switch mistaken {
        case .outsideRepositories,
             .inTheRepository:
            home.mkdir(folder)
        case .anotherRepository:
            _ = WorktreeFixture(home, at: folder)
        case .anothersWorktree:
            WorktreeFixture(home, at: "\(home.projects)/Other").add(folder, branch: "other")
        }
        home.write("\(folder)/notes.txt", "draft\n")
        return folder
    }

    private func engineWithOldGit() throws -> Engine {
        let engine = try self.mac.engine()
        var tools = engine.tools
        tools.git = LiveGitClient(runner: OldGit(git: LiveProcessRunner(environment: self.mac.home.environment)))
        return try Engine(config: engine.config, tools: tools)
    }

    @Test(arguments: Mistaken.allCases)
    func `a folder that isn't the worktree git lists stays, whatever was accepted`(mistaken: Mistaken) async throws {
        let folder = self.folder(mistaken)
        let engine = try self.engineWithOldGit()
        let listed = try #require(await engine.extras().worktrees.first {
            $0.path == folder && $0.repository == self.fixture.repository
        })
        let loss = await engine.loss(of: listed)
        #expect(await engine.removeWorktree(listed, accepting: loss ?? WorktreeLoss()) == .failed)
        #expect(self.mac.home.exists("\(folder)/notes.txt"))
        #expect(loss == nil, "nothing is asked about it either")
    }
}
