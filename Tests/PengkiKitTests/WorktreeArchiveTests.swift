import Testing
@testable import PengkiKit

/// What a worktree holds in the build folders git ignores that no build makes
/// again: an Xcode archive, or a git repository someone cloned there.
@Suite("Worktrees holding an Xcode archive or a repository")
struct WorktreeArchiveTests {
    private let mac = FakeMac()
    private let path: String
    private let fixture: WorktreeFixture

    init() {
        self.fixture = WorktreeFixture(self.mac.home)
        self.path = self.fixture.add(self.mac.home.path(".tool/worktrees/ship"), branch: "ship")
        self.mac.home.fill("\(self.path)/build/output")
    }

    @Test(arguments: [
        "build/App.xcarchive", "node_modules/a/b/Runner.XCArchive", "Cafe\u{301}/build/App.xcarchive",
        "build/\u{301}Ship/App.xcarchive",
    ])
    func `an archive made since the listing is named, and goes to the Trash only once that is accepted`(
        archive: String,
    ) async throws {
        let engine = try self.mac.engine()
        let before = try #require(await engine.extras().worktrees.first)
        #expect(before.wouldLose == nil)
        self.mac.home.fill("\(self.path)/\(archive)/dSYMs")

        let loss = WorktreeLoss(archives: [archive])
        #expect(await engine.removeWorktree(before) == .holdsMore(loss))
        #expect(self.mac.home.isFile("\(self.path)/\(archive)/dSYMs/file"))
        let after = try #require(await engine.extras().worktrees.first)
        #expect(after.wouldLose == "Holds an Xcode archive, \(archive)")
        let report = await self.mac.run([], as: .product).standardOutput
        #expect(report.contains("Holds an Xcode archive") && !report.contains("worktree remove"))

        guard case .trashed = await engine.removeWorktree(after, accepting: loss) else {
            Issue.record("not moved to the Trash")
            return
        }

        #expect(!self.mac.home.exists(self.path))
        #expect(!self.mac.tools.log.calls.contains { $0.contains("worktree remove") })
    }

    @Test
    func `every archive and repository is named, but no package's clone`() async throws {
        let home = self.mac.home
        for name in ["build/B.xcarchive", "build/A.xcarchive", "dist/C.xcarchive"] {
            home.fill("\(self.path)/\(name)/dSYMs")
        }
        for name in ["node_modules/kit", "build/api"] {
            _ = WorktreeFixture(home, at: "\(self.path)/\(name)")
        }
        // What resolving a Swift package's dependencies makes, and makes again.
        home.mkdir("\(self.path)/.build/checkouts/parser/.git")
        home.makeBareRepository("\(self.path)/.build/repositories/parser-09d89c53")
        let engine = try self.mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(await engine.loss(of: worktree) == WorktreeLoss(
            archives: ["build/A.xcarchive", "build/B.xcarchive", "dist/C.xcarchive"],
            repositories: ["build/api", "node_modules/kit"],
        ))
    }

    @Test
    func `a repository in a build folder is named`() async throws {
        _ = WorktreeFixture(self.mac.home, at: "\(self.path)/node_modules/kit")
        let engine = try self.mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.wouldLose == "Holds a git repository, node_modules/kit")
        #expect(await engine.removeWorktree(worktree) == .holdsMore(WorktreeLoss(repositories: ["node_modules/kit"])))
    }

    @Test(arguments: ["build/api.git", "build/\u{301}api.git"])
    func `a bare repository in a build folder is named, and stays until that is accepted`(
        bare: String,
    ) async throws {
        let engine = try self.mac.engine()
        let before = try #require(await engine.extras().worktrees.first)
        self.fixture.git(["init", "-q", "--bare", "\(self.path)/\(bare)"])

        #expect(await engine.removeWorktree(before) == .holdsMore(WorktreeLoss(repositories: [bare])))
        #expect(self.mac.home.isFile("\(self.path)/\(bare)/HEAD"))
        let after = try #require(await engine.extras().worktrees.first)
        #expect(after.wouldLose == "Holds a git repository, \(bare)")
    }

    @Test
    func `a bare repository is named too when git tracks its HEAD and ignores its commits`() async throws {
        let bare = "\(self.path)/build/api.git"
        self.fixture.git(["init", "-q", "--bare", bare])
        self.mac.home.write("\(self.path)/.gitignore", "description\nhooks/\ninfo/\nobjects/\noutput/\nrefs/\n")
        self.fixture.git(["-C", self.path, "add", ".gitignore", "build"])
        self.fixture.commit(in: self.path, "Track the settings of a repository")
        self.fixture.git(["-C", self.path, "push", "-q", bare, "HEAD:refs/heads/mine"])

        let engine = try self.mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.wouldLose == "Holds a git repository, build/api.git")
        #expect(await engine.removeWorktree(worktree) == .holdsMore(WorktreeLoss(repositories: ["build/api.git"])))
        #expect(self.mac.home.isFile("\(bare)/HEAD"))
    }

    @Test
    func `a repository made around files git tracks already is named, though git lists nothing of it`() async throws {
        let kit = "\(self.path)/Sources/Kit"
        self.mac.home.write("\(kit)/Kit.swift", "kit")
        self.fixture.git(["-C", self.path, "add", "Sources"])
        self.fixture.commit(in: self.path, "Add a kit")
        self.fixture.git(["init", "-q", kit])
        self.fixture.git(["-C", kit, "add", "Kit.swift"])
        self.fixture.commit(in: kit, "Start a history of its own")

        let engine = try self.mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.changes == 0 && worktree.wouldLose == "Holds a git repository, Sources/Kit")
        let loss = WorktreeLoss(repositories: ["Sources/Kit"])
        #expect(await engine.removeWorktree(worktree) == .holdsMore(loss))
        #expect(self.mac.home.exists("\(kit)/.git"))

        // With a change beside it, the question for the Trash names both.
        self.mac.home.write("\(kit)/New.swift", "new")
        #expect(await engine.loss(of: worktree) == WorktreeLoss(
            changedFiles: ["Sources/Kit/New.swift"],
            repositories: ["Sources/Kit"],
        ))
    }

    @Test
    func `another repository's worktree over files git tracks is named, since git may ignore what is changed in it`()
        async throws
    {
        let other = WorktreeFixture(self.mac.home, at: self.mac.home.path("Elsewhere/Kit"))
        self.mac.home.write("\(other.repository)/dist/index.js", "kit")
        other.git(["-C", other.repository, "add", "-f", "dist"])
        other.commit(in: other.repository, "Track the output")
        let kit = "\(self.path)/Kit"
        self.mac.home.write("\(kit)/README", "App\n")
        self.fixture.git(["-C", self.path, "add", "Kit"])
        self.fixture.commit(in: self.path, "Add a kit")
        try TreeRemover().remove(kit)
        other.add(kit, branch: "mine")
        self.fixture.git(["-C", self.path, "add", "Kit/.gitignore"])
        self.fixture.commit(in: self.path, "Ignore the same there")
        self.mac.home.write("\(kit)/dist/index.js", "changed by hand")

        let engine = try self.mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.changes == 0 && worktree.wouldLose == "Holds a git repository, Kit")
        #expect(await engine.removeWorktree(worktree) == .holdsMore(WorktreeLoss(repositories: ["Kit"])))
        #expect(self.mac.home.isFile("\(kit)/dist/index.js"))
    }

    @Test
    func `the clones resolving packages makes are nothing to lose`() async throws {
        let package = WorktreeFixture(self.mac.home, at: self.mac.home.path("Elsewhere/parser"))
        let build = "\(self.path)/.build"
        for folder in [build, "\(build)/index-build"] {
            let clone = "\(folder)/repositories/parser-09d89c53"
            package.git(["clone", "-q", "--mirror", self.mac.home.path("Elsewhere/parser"), clone])
            package.git(["clone", "-q", clone, "\(folder)/checkouts/parser"])
        }
        let engine = try self.mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.wouldLose == nil)
        #expect(await engine.removeWorktree(worktree) == .removed)
    }

    @Test
    func `an archive whose files git ignores one by one is named too`() async throws {
        self.mac.home.write("\(self.path)/.gitignore", "*.bin\nfile\n")
        self.fixture.git(["-C", self.path, "commit", "-qam", "Ignore less"])
        self.mac.home.write("\(self.path)/build/App.xcarchive/symbols.bin", "symbols")

        let worktree = try #require(await self.mac.engine().extras().worktrees.first)
        #expect(worktree.changes == 0)
        #expect(worktree.wouldLose == "Holds an Xcode archive, build/App.xcarchive")
    }

    @Test
    func `an archive git tracks, a link to one or a file called like one is nothing to lose`() async throws {
        self.mac.home.write("\(self.path)/Fixtures/Sample.xcarchive/Info.plist", "sample")
        self.fixture.git(["-C", self.path, "add", "Fixtures"])
        self.fixture.commit(in: self.path, "Add a sample")
        let archive = self.mac.home.path("Archives/App.xcarchive")
        self.mac.home.fill("\(archive)/dSYMs")
        self.mac.home.symlink(archive, at: "\(self.path)/build/Latest.xcarchive")
        self.mac.home.touch("\(self.path)/build/Notes.xcarchive")

        let engine = try self.mac.engine()
        let worktree = try #require(await engine.extras().worktrees.first)
        #expect(worktree.wouldLose == nil)
        #expect(await engine.removeWorktree(worktree) == .removed)
        #expect(self.mac.home.isFile("\(archive)/dSYMs/file"))
    }

    @Test
    func `an archive git tracks is nothing to lose for a .DS_Store in it, but is for its symbols`() async throws {
        let archive = "\(self.path)/Fixtures/Sample.xcarchive"
        self.mac.home.write("\(self.path)/.gitignore", ".DS_Store\n*.bin\nfile\n")
        self.mac.home.write("\(archive)/dSYMs/Info.plist", "sample")
        self.fixture.git(["-C", self.path, "add", ".gitignore", "Fixtures"])
        self.fixture.commit(in: self.path, "Add a sample")
        self.mac.home.write("\(archive)/.DS_Store", "finder")
        self.mac.home.write("\(archive)/dSYMs/.DS_Store", "finder")

        let engine = try self.mac.engine()
        let before = try #require(await engine.extras().worktrees.first)
        #expect(before.wouldLose == nil)
        #expect(await engine.loss(of: before) == WorktreeLoss())

        self.mac.home.write("\(archive)/dSYMs/symbols.bin", "symbols")
        #expect(await engine.loss(of: before)?.archives == ["Fixtures/Sample.xcarchive"])
    }

    @Test(arguments: HiddenArchive.Obstacle.allCases)
    func `one that can't be looked all through says so`(obstacle: HiddenArchive.Obstacle) async throws {
        let engine = try self.mac.engine()
        let before = try #require(await engine.extras().worktrees.first)
        let hidden = HiddenArchive(in: "\(self.path)/build", behind: obstacle)
        defer { hidden.close() }

        #expect(await engine.removeWorktree(before) == .holdsMore(WorktreeLoss(sawAll: false)))
        #expect(hidden.hasItsFile)
        let after = try #require(await engine.extras().worktrees.first)
        #expect(after.wouldLose == "Couldn't look all through it")
    }
}
