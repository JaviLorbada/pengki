import Testing
@testable import PengkiKit

@Suite("Git tracking")
struct GitTrackingTests {
    private func check(
        _ folder: String,
        home: FakeHome,
        environment: [String: String] = [:],
        git: any GitClient,
    ) async throws -> (Bool, [String]) {
        let policy = try PathPolicy(home: home.home)
        var warnings: [String] = []
        let untracked = await GitTracking.isUntracked(
            folder, environment: environment, git: git, policy: policy, warn: { warnings.append($0) },
        )
        return (untracked, warnings)
    }

    @Test
    func `without any .git up the tree, git is never asked`() async throws {
        let home = FakeHome()
        let log = CallLog()
        home.fill(home.path("Workspace/App/.build"))
        let (untracked, warnings) = try await check(
            home.path("Workspace/App/.build"),
            home: home,
            git: FakeGit(log: log) { _, _ in "tracked" },
        )
        #expect(untracked)
        #expect(warnings.isEmpty)
        #expect(log.calls.isEmpty)
    }

    @Test
    func `git's answer decides when a .git exists, and any failure keeps the folder`() async throws {
        let home = FakeHome()
        let log = CallLog()
        home.fill(home.path("Workspace/App/.build"))
        home.mkdir(home.path("Workspace/.git"))
        let folder = home.path("Workspace/App/.build")

        #expect(try await self.check(folder, home: home, git: FakeGit(log: log) { _, _ in "" }).0)
        #expect(try await !self.check(folder, home: home, git: FakeGit(log: log) { _, _ in ".build/file" }).0)
        let (untracked, warnings) = try await check(folder, home: home, git: FakeGit(log: log) { _, _ in nil })
        #expect(!untracked)
        #expect(warnings == ["Skipped ~/Workspace/App/.build: couldn't check whether git tracks it."])
        #expect(log.calls.first == "git -C \(home.path("Workspace/App")) ls-files -- .build")
    }

    @Test
    func `a repository above a folder whose name starts with an accent is asked`() async throws {
        let home = FakeHome()
        let log = CallLog()
        home.mkdir(home.path("Workspace/.git"))
        let folder = home.fill(home.path("Workspace/\u{301}App/node_modules"))
        #expect(try await !self.check(folder, home: home, git: FakeGit(log: log) { _, _ in "node_modules/file" }).0)
        #expect(log.calls == ["git -C \(home.path("Workspace/\u{301}App")) ls-files -- node_modules"])
    }

    @Test
    func `GIT_DIR or GIT_WORK_TREE alone is enough to ask git`() async throws {
        let home = FakeHome()
        let log = CallLog()
        let folder = home.path("Workspace/App/.build")
        home.fill(folder)
        let git = FakeGit(log: log) { _, _ in nil }
        #expect(try await !self.check(folder, home: home, environment: ["GIT_DIR": "/x"], git: git).0)
        #expect(try await !self.check(folder, home: home, environment: ["GIT_WORK_TREE": "/x"], git: git).0)
        #expect(try await self.check(folder, home: home, environment: ["GIT_DIR": ""], git: git).0)
    }

    /// The path git's index records, and the folder's on the disk.
    @Test(arguments: [
        ("App/Build", "App/build"),
        ("App/build", "app/build"),
        ("[App]/Build", "[App]/build"),
        ("App*/Build", "App*/build"),
        (":App/Build", ":App/build"),
        (":(top)App/build", ":(top)App/build"),
    ])
    func `a folder git tracks is kept whatever its letter case and characters`(
        tracked: String,
        onDisk: String,
    ) async throws {
        let home = FakeHome()
        let folder = self.repository(tracking: tracked, onDisk: onDisk, in: home)
        let (untracked, warnings) = try await self.checkWithRealGit(folder, home: home)
        #expect(!untracked)
        #expect(warnings.isEmpty, "git answered")
    }

    @Test
    func `a folder git tracks is kept when the environment turns pathspec magic off`() async throws {
        let home = FakeHome()
        let folder = self.repository(tracking: "App/build", onDisk: "App/build", in: home)
        #expect(try await !self.checkWithRealGit(folder, home: home, adding: ["GIT_LITERAL_PATHSPECS": "1"]).0)
    }

    @Test
    func `a folder is untracked when git tracks only one its name would match as a pattern`() async throws {
        let home = FakeHome()
        let folder = self.repository(tracking: "Apps/build", onDisk: "App*/build", in: home)
        let (untracked, warnings) = try await self.checkWithRealGit(folder, home: home)
        #expect(untracked)
        #expect(warnings.isEmpty)
    }

    /// Each value is a path in the fake home.
    @Test(arguments: [
        ["GIT_DIR": "dotfiles/.git"],
        ["GIT_DIR": "dotfiles/.git", "GIT_WORK_TREE": ""],
        ["GIT_INDEX_FILE": "dotfiles/.git/index"],
    ])
    func `a folder its project tracks is kept when the environment names another repository`(
        variables: [String: String],
    ) async throws {
        let home = FakeHome()
        home.git(["init", "-q", home.path("dotfiles")])
        let environment = variables.mapValues { home.path($0) }
        let tracked = self.repository(tracking: "App/build", onDisk: "App/build", in: home)
        #expect(try await !self.checkWithRealGit(tracked, home: home, adding: environment).0)

        let untracked = home.fill("\(home.projects)/Repository/Other/build")
        #expect(try await self.checkWithRealGit(untracked, home: home, adding: environment).0, "both say untracked")
    }

    @Test
    func `a folder inside a project is kept unless the repository the environment names answers too`() async throws {
        let home = FakeHome()
        let folder = self.repository(tracking: "Other/build", onDisk: "App/build", in: home)
        #expect(try await self.checkWithRealGit(folder, home: home).0)
        let missing = ["GIT_DIR": home.path("missing.git")]
        let (untracked, warnings) = try await self.checkWithRealGit(folder, home: home, adding: missing)
        #expect(!untracked)
        #expect(warnings.count == 1)
    }

    /// A project whose index records a file in `tracked`, with the folder
    /// `onDisk` in it, which it returns.
    private func repository(tracking tracked: String, onDisk: String, in home: FakeHome) -> String {
        let repository = "\(home.projects)/Repository"
        let emptyFile = "e69de29bb2d1d6434b8b29ae775ad8c2e48c5391"
        home.git(["init", "-q", repository])
        home.git(["-C", repository, "update-index", "--add", "--cacheinfo", "100644,\(emptyFile),\(tracked)/file"])
        return home.fill("\(repository)/\(onDisk)")
    }

    private func checkWithRealGit(
        _ folder: String,
        home: FakeHome,
        adding variables: [String: String] = [:],
    ) async throws -> (Bool, [String]) {
        let environment = home.environment.merging(variables) { $1 }
        let git = LiveGitClient(runner: LiveProcessRunner(environment: environment))
        return try await self.check(folder, home: home, environment: environment, git: git)
    }

    @Test
    func `A missing git binary keeps the folder`() async throws {
        let home = FakeHome()
        home.fill(home.path("Workspace/App/.build"))
        home.mkdir(home.path("Workspace/App/.git"))
        let git = LiveGitClient(runner: LiveProcessRunner(environment: ["PATH": home.path("empty-bin")]))
        let (untracked, warnings) = try await check(home.path("Workspace/App/.build"), home: home, git: git)
        #expect(!untracked)
        #expect(warnings.count == 1)
    }
}
