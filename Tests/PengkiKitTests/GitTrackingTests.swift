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
