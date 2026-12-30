import Darwin
import Foundation
import Testing
@testable import PengkiKit

@Suite("Repositories that need no question about worktrees")
struct RepositoryFolderTests {
    private let home = FakeHome()

    private var repository: String {
        "\(self.home.projects)/App"
    }

    @Test
    func `a scan asks git only about the repository with a worktree, and lists it`() async throws {
        let mac = FakeMac(home: self.home)
        self.home.git(["init", "-q", "\(self.home.projects)/Plain"])
        WorktreeFixture(self.home).add(self.home.path(".tool/worktrees/clean"), branch: "clean")

        let listed = try await mac.engine().extras().worktrees

        #expect(listed.map(\.name) == ["clean"])
        #expect(self.repositoriesAsked(in: mac) == ["App"])
    }

    @Test
    func `the worktrees of odd repositories are the ones listed when git is asked about every repository`(
    ) async throws {
        let projects = self.home.projects
        self.home.git(["init", "-q", "\(projects)/Plain"])

        let app = WorktreeFixture(self.home)
        app.add(self.home.path(".tool/worktrees/clean"), branch: "clean")
        let locked = app.add(self.home.path(".tool/worktrees/locked"), branch: "locked")
        app.git(["-C", app.repository, "worktree", "lock", locked])
        try FileManager.default.removeItem(atPath: app.add(self.home.path(".tool/worktrees/gone"), branch: "gone"))

        // One whose only worktree is gone, though git still keeps its entry.
        let emptied = WorktreeFixture(self.home, at: "\(projects)/Emptied")
        try FileManager.default.removeItem(atPath: emptied.add(self.home.path(".tool/worktrees/last"), branch: "last"))

        // A project that is itself a worktree of a repository elsewhere, and one of a bare repository.
        let elsewhere = WorktreeFixture(self.home, at: self.home.path("Elsewhere/Tool"))
        elsewhere.add("\(projects)/Tool-fix", branch: "fix")
        let bare = self.home.path("Elsewhere/Tool.git")
        elsewhere.git(["clone", "-q", "--bare", elsewhere.repository, bare])
        elsewhere.git(["-C", bare, "worktree", "add", "-q", "-b", "feature", "\(projects)/Tool-feature"])

        // A submodule, and a worktree of it.
        let host = WorktreeFixture(self.home, at: "\(projects)/Host")
        host.git([
            "-C", host.repository, "-c", "protocol.file.allow=always",
            "submodule", "--quiet", "add", elsewhere.repository, "Library",
        ])
        host.git([
            "-C", "\(host.repository)/Library", "worktree", "add", "-q", "-b", "sub", "\(projects)/Library-sub",
        ])

        let mac = FakeMac(home: self.home)
        let engine = try mac.engine()
        let listed = await engine.extras().worktrees
        #expect(listed.map(\.name).sorted() == ["Library-sub", "Tool-feature", "Tool-fix", "clean", "locked"])
        #expect(listed.filter(\.isLocked).map(\.name) == ["locked"])
        #expect(self.repositoriesAsked(in: mac) == ["App", "Emptied", "Library", "Tool", "Tool.git"])

        // With one of git's variables set, git is asked about them all.
        let askingAll = FakeMac(home: self.home)
        var config = engine.config
        config.environment["GIT_NO_REPLACE_OBJECTS"] = "1"
        let all = try await Engine(config: config, tools: askingAll.tools.tools).extras().worktrees
        #expect(all.sorted { $0.path < $1.path } == listed.sorted { $0.path < $1.path })
        #expect(self.repositoriesAsked(in: askingAll)
            == ["App", "Emptied", "Host", "Library", "Plain", "Tool", "Tool.git"])
    }

    @Test
    func `a repository without worktrees has none, on a branch, detached or once its last one is gone`() {
        self.home.git(["init", "-q", self.repository])
        #expect(!self.mayHaveWorktrees())
        self.home.write("\(self.repository)/.git/HEAD", String(repeating: "a1", count: 20) + "\n")
        #expect(!self.mayHaveWorktrees())
        self.home.mkdir("\(self.repository)/.git/worktrees")
        #expect(!self.mayHaveWorktrees())
    }

    @Test(arguments: ["GIT_DIR", "GIT_COMMON_DIR", "GIT_WORK_TREE"])
    func `git is asked when the environment names a repository`(variable: String) {
        self.home.git(["init", "-q", self.repository])

        #expect(self.mayHaveWorktrees(environment: [variable: "/elsewhere"]))
    }

    @Test
    func `git is asked when the worktrees folder can't be read`() {
        self.home.git(["init", "-q", self.repository])
        let worktrees = "\(self.repository)/.git/worktrees"
        self.home.mkdir(worktrees)
        unsafe chmod(worktrees, 0)
        defer { unsafe chmod(worktrees, 0o755) }

        #expect(self.mayHaveWorktrees())
    }

    @Test
    func `git is asked when it would read another repository's folder`() {
        self.home.git(["init", "-q", self.repository])
        self.home.write("\(self.repository)/.git/commondir", "../../Other/.git\n")
        #expect(self.mayHaveWorktrees())

        let linked = "\(self.home.projects)/Linked"
        self.home.symlink("\(self.repository)/.git", at: "\(linked)/.git")
        #expect(RepositoryFolder(path: linked).mayHaveLinkedWorktrees(environment: [:]))
    }

    @Test(arguments: ["", "main\n", "\nref: refs/heads/main\n"])
    func `git is asked about a .git it may not take for a repository`(head: String) {
        self.home.git(["init", "-q", self.repository])
        self.home.write("\(self.repository)/.git/HEAD", head)
        #expect(self.mayHaveWorktrees())

        self.home.mkdir("\(self.home.projects)/Empty/.git")
        #expect(RepositoryFolder(path: "\(self.home.projects)/Empty").mayHaveLinkedWorktrees(environment: [:]))
    }

    @Test
    func `git is asked when HEAD is a symlink, which it takes by where it points`() throws {
        self.home.git(["init", "-q", self.repository])
        let head = "\(self.repository)/.git/HEAD"
        try FileManager.default.moveItem(atPath: head, toPath: "\(self.repository)/head-backup")
        self.home.symlink("../head-backup", at: head)

        #expect(self.mayHaveWorktrees())
    }

    /// The names of the repositories git was asked about, sorted.
    private func repositoriesAsked(in mac: FakeMac) -> [String] {
        mac.tools
            .log
            .calls
            .filter { $0.hasSuffix(" worktree list --porcelain") }
            .map { FileSystem.basename(String($0.dropLast(" worktree list --porcelain".count))) }
            .sorted()
    }

    private func mayHaveWorktrees(environment: [String: String] = [:]) -> Bool {
        RepositoryFolder(path: self.repository).mayHaveLinkedWorktrees(environment: environment)
    }

    @Test
    func `a .git that can't be read may be a linked worktree's, and one that is gone isn't`() {
        let home = FakeHome()
        let file = home.path("Tree/.git")
        home.write(file, "gitdir: /r/.git/worktrees/tree\n")
        home.write(home.path("Submodule/.git"), "gitdir: ../.git/modules/lib\n")
        home.write(home.path("Away/.git"), "gitdir: ../Closed/lib\n")
        home.mkdir(home.path("Repository/.git"))
        home.symlink(home.path("missing"), at: home.path("Dangling/.git"))
        home.symlink(file, at: home.path("Link/.git"))
        home.symlink(home.path("Closed/file"), at: home.path("Hidden/.git"))
        home.touch(home.path("Closed/file"))
        func isLinkedWorktree(_ folder: String) -> Bool? {
            RepositoryFolder(path: home.path(folder)).isLinkedWorktree
        }
        #expect(["Tree", "Link"].map(isLinkedWorktree) == [true, true])
        #expect(["Submodule", "Away", "Repository", "Dangling", "None"].map(isLinkedWorktree)
            == [false, false, false, false, false])

        unsafe chmod(file, 0)
        unsafe chmod(home.path("Closed"), 0)
        defer { unsafe chmod(home.path("Closed"), 0o755) }
        #expect(["Tree", "Away", "Link", "Hidden", "Closed"].map(isLinkedWorktree) == [nil, nil, nil, nil, nil])
    }

    /// Git takes each of these.
    @Test(arguments: [
        "App/.git/worktrees/tree/", "App/.git/worktrees/tree//", "App/.git/worktrees/tree/.",
        "App/.git/worktrees//tree", "App/.git/worktrees/./tree", "App/.git/worktrees/tree/logs/..",
        "App/.git/worktrees/other/../tree", "App/.git/refs/../worktrees/tree", "App/.git/WORKTREES/tree",
        "App/.git/worktrees/tree\r", "App/.git/worktrees/tree\n\n", "New\nline/.git/worktrees/tree",
    ])
    func `a linked worktree is one however its .git spells where git keeps it, also once that is gone`(
        spelling: String,
    ) {
        let home = FakeHome()
        home.write(home.path("Full/.git"), "gitdir: \(home.path(spelling))\n")
        home.write(home.path("Relative/.git"), "gitdir: ../\(spelling)\n")

        #expect(RepositoryFolder(path: home.path("Full")).isLinkedWorktree == true)
        #expect(RepositoryFolder(path: home.path("Relative")).isLinkedWorktree == true)
    }

    @Test
    func `a linked worktree is one through any link to where git keeps it`() {
        let home = FakeHome()
        let kept = home.path("App/.git/worktrees/tree")
        home.write("\(kept)/commondir", "../..\n")
        home.symlink(kept, at: home.path("Kept"))
        home.symlink(FileSystem.dirname(kept), at: home.path("All"))
        for spelling in ["Kept", "Kept/.", "Kept/../tree", "All/tree"] {
            home.write(home.path("Tree/.git"), "gitdir: ../\(spelling)\n")
            #expect(RepositoryFolder(path: home.path("Tree")).isLinkedWorktree == true, "\(spelling)")
            #expect(
                WorktreeScanner().repository(ofWorktree: home.path("Tree"))
                    == FileSystem.physicalDirectory(home.path("App")),
                "\(spelling)",
            )
        }

        home.symlink(kept, at: home.path("Linked/.git"))
        #expect(RepositoryFolder(path: home.path("Linked")).isLinkedWorktree == true)
    }
}
