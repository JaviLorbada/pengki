import Foundation
import Testing
@testable import PengkiKit

/// What becomes of a worktree that something still works in, or whose
/// repository goes on, around its way to the Trash and back.
@Suite("Worktrees that change meanwhile")
struct WorktreeMeanwhileTests {
    private let mac = FakeMac()
    private let fixture: WorktreeFixture

    init() {
        self.fixture = WorktreeFixture(self.mac.home)
    }

    private var git: LiveGitClient {
        LiveGitClient(runner: LiveProcessRunner(environment: self.mac.home.environment))
    }

    private func add(branch: String? = "task") -> String {
        self.fixture.add(self.mac.home.path(".tool/worktrees/task"), branch: branch)
    }

    private func listed(_ engine: Engine) async throws -> GitWorktree {
        try #require(await engine.extras().worktrees.first { $0.name == "task" })
    }

    private func trashed(_ engine: Engine) async throws -> TrashedWorktree {
        let worktree = try await self.listed(engine)
        let loss = try #require(await engine.loss(of: worktree))
        guard case let .trashed(trashed) = await engine.removeWorktree(worktree, accepting: loss) else {
            throw CocoaError(.fileWriteUnknown)
        }

        return trashed
    }

    @Test(arguments: [false, true])
    func `a branch that moved on isn't taken back, as that would change the files or what is staged`(
        isStaged: Bool,
    ) async throws {
        let home = self.mac.home
        let path = self.add()
        home.write("\(path)/notes.txt", "draft\n")
        if isStaged {
            home.write("\(path)/README", "Newer\n")
            self.fixture.git(["-C", path, "add", "README"])
        }
        let status = await self.git.status(in: path)
        let engine = try self.mac.engine()
        let trashed = try await self.trashed(engine)
        #expect(trashed.branch == "task")

        let repository = self.fixture.repository
        self.fixture.git(["-C", repository, "switch", "-q", "task"])
        home.write("\(repository)/README", "Newer\n")
        self.fixture.git(["-C", repository, "commit", "-qam", "Newer"])
        self.fixture.git(["-C", repository, "switch", "-q", "main"])

        #expect(await engine.putBack(trashed) == .incomplete)
        #expect(try String(contentsOfFile: "\(path)/README", encoding: .utf8) == (isStaged ? "Newer\n" : "App\n"))
        #expect(await self.git.status(in: path) == status)
        #expect(try await self.listed(engine).branch == nil)
    }

    @Test
    func `a file added to a folder that was named is news, and the list still counts the folder once`() async throws {
        let home = self.mac.home
        let path = self.add()
        home.write("\(path)/scratch/a", "a\n")
        let engine = try self.mac.engine()
        let worktree = try await self.listed(engine)
        let told = try #require(await engine.loss(of: worktree))

        home.write("\(path)/scratch/deep/b", "b\n")
        let now = try #require(await engine.loss(of: worktree))
        #expect(await engine.removeWorktree(worktree, accepting: told) == .holdsMore(now))
        #expect(now != told && now.changedFiles == ["scratch/"])
        #expect(home.exists("\(path)/scratch/deep/b"))
        #expect(try await self.listed(engine).changes == 1)
        #expect(await engine.removeWorktree(worktree, accepting: now).isGone)
    }
}
