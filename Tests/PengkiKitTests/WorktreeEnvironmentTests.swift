import Darwin
import Testing
@testable import PengkiKit

@Suite("Git worktrees, with git's variables naming another repository")
struct WorktreeEnvironmentTests {
    private let builds = WorktreeBuilds()

    /// An engine whose environment, and so its git, has `variables` too.
    private func engine(with variables: [String: String] = [:]) throws -> Engine {
        let mac = self.builds.mac
        mac.tools.gitEnvironment = mac.home.environment.merging(variables) { $1 }
        var config = try mac.engine().config
        config.environment = mac.tools.gitEnvironment
        return try Engine(config: config, dependencies: Dependencies(tools: mac.tools.tools, clock: self.builds.later))
    }

    /// Another repository, with a worktree and a file added and not committed.
    private func other() -> WorktreeFixture {
        let other = WorktreeFixture(self.builds.mac.home, at: "\(self.builds.home)/Workspace/Other")
        other.add("\(self.builds.home)/.agent/worktrees/other", branch: "other")
        self.builds.mac.home.touch("\(other.repository)/New")
        other.git(["-C", other.repository, "add", "New"])
        return other
    }

    @Test(arguments: [("GIT_DIR", ".git"), ("GIT_COMMON_DIR", ".git"), ("GIT_INDEX_FILE", ".git/index")])
    func `each repository's worktrees are listed as they are, whatever a variable names`(
        variable: String,
        path: String,
    ) async throws {
        let other = self.other()

        let plain = try await self.engine().extras().worktrees
        #expect(plain.map(\.name).sorted() == ["feature", "other"])
        let listed = try await self.engine(with: [variable: "\(other.repository)/\(path)"]).extras().worktrees
        #expect(listed.sorted { $0.path < $1.path } == plain.sorted { $0.path < $1.path })
    }

    @Test(arguments: ["GIT_DIR", "GIT_COMMON_DIR"])
    func `build folders in a repository's own worktrees count, or are said to be missing`(
        variable: String,
    ) async throws {
        let folder = self.builds.build(in: self.builds.worktree)
        let engine = try self.engine(with: [variable: "\(self.other().repository)/.git"])
        let all = try await self.builds.scan(with: engine)
        #expect(all.result.paths == [folder])
        #expect(all.result.sizeKnown)
        #expect(all.warnings == [])

        unsafe chmod("\(self.builds.fixture.repository)/.git/worktrees/feature/gitdir", 0)
        let short = try await self.builds.scan(with: engine)
        #expect(!short.result.sizeKnown)
        let app = "\(self.builds.home)/Workspace/App"
        #expect(short.warnings
            == ["Couldn't list the worktrees of \(app), so build folders in them may be missing."])
    }

    @Test
    func `a worktree with a commit on no branch stays, though GIT_DIR names the main checkout`() async throws {
        let fixture = self.builds.fixture
        let loose = fixture.add("\(self.builds.home)/.agent/worktrees/loose", branch: nil)
        fixture.commit(in: loose, "Only here")
        let engine = try self.engine(with: ["GIT_DIR": "\(fixture.repository)/.git"])

        let worktrees = await engine.extras().worktrees
        let kept = try #require(worktrees.first { $0.name == "loose" })
        #expect(!kept.commitsKept)
        #expect(await engine.removeWorktree(kept) == .holdsMore(WorktreeLoss(commits: 1)))
        #expect(self.builds.mac.home.exists("\(loose)/README"))
        let clean = try #require(worktrees.first { $0.name == "feature" })
        #expect(await engine.removeWorktree(clean) == .removed)
    }

    @Test(arguments: [("GIT_DIR", ".git"), ("GIT_COMMON_DIR", ".git"), ("GIT_INDEX_FILE", ".git/index")])
    func `a worktree goes to the Trash and back in its own repository, whatever a variable names`(
        variable: String,
        path: String,
    ) async throws {
        let fixture = self.builds.fixture
        let other = self.other()
        let loose = fixture.add("\(self.builds.home)/.agent/worktrees/loose", branch: nil)
        fixture.commit(in: loose, "Only here")
        self.builds.mac.home.write("\(self.builds.worktree)/README", "Changed\n")
        let folders = [fixture.repository, self.builds.worktree, loose, other.repository]
        let before = await self.said(of: folders)
        let engine = try self.engine(with: [variable: "\(other.repository)/\(path)"])

        for (name, branch, made) in [("feature", "feature", nil), ("loose", nil, "pengki-loose")] {
            let worktree = try #require(await engine.extras().worktrees.first { $0.name == name })
            let loss = try #require(await engine.loss(of: worktree))
            guard case let .trashed(trashed) = await engine.removeWorktree(worktree, accepting: loss) else {
                Issue.record("\(name) stayed")
                return
            }

            #expect(trashed.branch == branch && trashed.keptBranch == made)
            #expect(await engine.putBack(trashed) == .back)
        }
        #expect(await self.said(of: folders) == before)
    }

    /// All git says of the folders, without the variable: their worktrees,
    /// branches and changes.
    private func said(of folders: [String]) async -> [String?] {
        let git = LiveGitClient(runner: LiveProcessRunner(environment: self.builds.mac.home.environment))
        var said: [String?] = []
        for folder in folders {
            await said += [
                git.worktreeList(in: folder),
                git.status(in: folder),
                git.refsContainingHead(in: folder),
            ]
        }
        return said
    }
}
