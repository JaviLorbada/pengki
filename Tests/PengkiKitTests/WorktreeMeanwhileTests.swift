import Foundation
import Testing
@testable import PengkiKit

/// What becomes of a worktree that something still works in, or whose
/// repository goes on, around its way to the Trash and back.
@Suite("Worktrees that change meanwhile")
struct WorktreeMeanwhileTests {
    /// A step git waits in, with the branch still checked out.
    enum Step: CaseIterable {
        case squash
        case patch
        case picks
    }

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

    /// Something works in it while git gets it ready for the Trash.
    @Test(arguments: [false, true])
    func `what is made in it right before it goes keeps it there, and is asked about`(isCommit: Bool) async throws {
        let home = self.mac.home
        let fixture = self.fixture
        let path = self.add(branch: nil)
        fixture.commit(in: path, "Only here")
        self.mac.tools.onGitChange = { change in
            guard case .renewIndex = change else {
                return
            }

            if isCommit {
                fixture.commit(in: path, "Made meanwhile")
            } else {
                home.write("\(path)/.env", "TOKEN=1\n")
            }
        }
        let engine = try self.mac.engine()
        let worktree = try await self.listed(engine)
        let told = try #require(await engine.loss(of: worktree))
        #expect(told == WorktreeLoss(commits: 1))

        let now = WorktreeLoss(ignoredFiles: isCommit ? [] : [".env"], commits: isCommit ? 2 : 1)
        #expect(await engine.removeWorktree(worktree, accepting: told) == .holdsMore(now))
        #expect(home.exists("\(path)/README"))
        #expect(!home.exists("\(fixture.repository)/.git/refs/heads/pengki-task"))
    }

    @Test(arguments: [false, true])
    func `another folder that took its place is told of, with where it is when it can't go back`(
        comesBack: Bool,
    ) async throws {
        let home = self.mac.home
        let path = self.add()
        home.write("\(path)/notes.txt", "draft\n")
        let engine = try self.mac.engine()
        let worktree = try await self.listed(engine)
        let loss = try #require(await engine.loss(of: worktree))
        var tools = engine.tools
        tools.trash = HookedTrash(
            trash: FolderTrash(folder: self.mac.tools.trashFolder),
            onTrash: {
                try FileManager.default.moveItem(atPath: $0, toPath: home.path("Moved away"))
                home.write("\($0)/theirs", "theirs\n")
            },
            onPutBack: { _ in
                if !comesBack {
                    throw CocoaError(.fileWriteUnknown)
                }
            },
        )

        let removal = try await Engine(config: engine.config, tools: tools)
            .removeWorktree(worktree, accepting: loss)
        guard case let .kept(warning) = removal else {
            Issue.record("\(removal)")
            return
        }

        #expect(warning.contains("another folder took its place"))
        #expect(warning.contains("~/.Trash/task") == !comesBack)
        #expect(home.exists(comesBack ? "\(path)/theirs" : "\(self.mac.tools.trashFolder)/task/theirs"))
    }

    /// Git wouldn't take the branch back until the step is done.
    @Test(arguments: Step.allCases)
    func `its branch stays with it while a step git began waits in it`(step: Step) async throws {
        let home = self.mac.home
        let path = self.add()
        home.write("\(path)/README", "Ours\n")
        self.fixture.git(["-C", path, "commit", "-qam", "Ours"])
        let repository = self.fixture.repository
        for text in ["Theirs", "Theirs too"] {
            home.write("\(repository)/README", "\(text)\n")
            self.fixture.git(["-C", repository, "commit", "-qam", text])
        }
        switch step {
        case .squash:
            self.fixture.git(["-C", path, "merge", "-q", "--squash", "main"])
        case .patch:
            self.fixture.git(["-C", repository, "format-patch", "-q", "-1", "-o", home.path("Patches")])
            self.fixture.git(["-C", path, "am", "-q", home.path("Patches/0001-Theirs-too.patch")])
        case .picks:
            self.fixture.git(["-C", path, "cherry-pick", "main~1", "main"])
            home.write("\(path)/README", "Both\n")
            self.fixture.git(["-C", path, "commit", "-qam", "Both"])
        }
        home.write("\(path)/notes.txt", "draft\n")
        let before = await [self.git.worktreeList(in: repository), self.git.status(in: path)]
        let engine = try self.mac.engine()
        let trashed = try await self.trashed(engine)
        #expect(trashed.branch == nil)
        #expect(await engine.putBack(trashed) == .back)
        #expect(await [self.git.worktreeList(in: repository), self.git.status(in: path)] == before)
    }
}
