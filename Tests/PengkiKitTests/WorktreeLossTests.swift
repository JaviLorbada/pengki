import Testing
@testable import PengkiKit

/// What only a worktree holds, as it is read before removing it.
@Suite("What a worktree would lose")
struct WorktreeLossTests {
    private let mac = FakeMac()
    private let fixture: WorktreeFixture

    init() {
        self.fixture = WorktreeFixture(self.mac.home)
    }

    @Test
    func `changes and files git ignores are told by name, commits by number and a lock by its reason`() async throws {
        let home = self.mac.home
        let changed = self.fixture.add(home.path(".tool/worktrees/changed"), branch: "changed")
        home.write("\(changed)/README", "Changed\n")
        home.write("\(changed)/notes.txt", "draft\n")
        home.write("\(changed)/.env", "TOKEN=1\n")
        home.fill("\(changed)/node_modules/kit/index.js")
        let detached = self.fixture.add(home.path(".tool/worktrees/detached"), branch: nil)
        self.fixture.commit(in: detached, "Only here")
        self.fixture.commit(in: detached, "And here")
        let reason = #"on a "stick""#
        self.fixture.git(["-C", self.fixture.repository, "worktree", "lock", "--reason", reason, detached])
        self.fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")

        let engine = try self.mac.engine()
        var losses: [String: WorktreeLoss] = [:]
        for worktree in await engine.extras().worktrees {
            losses[worktree.name] = await engine.loss(of: worktree)
        }
        #expect(losses["changed"] == WorktreeLoss(changedFiles: ["README", "notes.txt"], ignoredFiles: [".env"]))
        #expect(losses["detached"] == WorktreeLoss(commits: 2, lock: reason))
        #expect(losses["clean"]?.isNothing == true)
    }

    @Test
    func `one with a submodule has something to lose, though nothing in it changed`() async throws {
        let home = self.mac.home
        let path = self.fixture.add(home.path(".tool/worktrees/task"), branch: "task")
        let kit = WorktreeFixture(home, at: home.path("Elsewhere/Kit"))
        let allowed = ["-C", path, "-c", "protocol.file.allow=always"]
        self.fixture.git(allowed + ["submodule", "add", "-q", kit.repository, "Kit"])
        self.fixture.commit(in: path, "Kit")
        let engine = try self.mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first { $0.name == "task" })
        #expect(await engine.loss(of: worktree) == WorktreeLoss(hasSubmodules: true))
        #expect(await engine.removeWorktree(worktree) == .holdsMore(WorktreeLoss(hasSubmodules: true)))
    }

    @Test
    func `the repository's own working copy, and a folder git doesn't list, can't be removed`() async throws {
        self.fixture.add(self.mac.home.path(".tool/worktrees/task"), branch: "task")
        let engine = try self.mac.engine()
        var worktree = try #require(await engine.extras().worktrees.first)
        for path in [self.fixture.repository, self.mac.home.fill(self.mac.home.path("Workspace/Other"))] {
            worktree.path = path
            #expect(await engine.loss(of: worktree) == nil)
            #expect(await engine.removeWorktree(worktree, accepting: WorktreeLoss(changedFiles: nil)) == .failed)
            #expect(self.mac.home.exists(path))
        }
    }
}
