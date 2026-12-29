import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// A disk mounted in a worktree after the scan, with git itself.
@MainActor
@Suite("Removing a worktree that got a disk")
struct WorktreeDiskFlowTests {
    @Test
    func `it stays whole, its row says why, and nothing offers git's command`() async throws {
        let fake = FakeApp()
        let atlas = "\(fake.home.path)/Workspace/Atlas"
        let folder = "\(fake.home.path)/Workspace/fix-login"
        FileManager.default.makeFolder(atlas)
        let runner = LiveProcessRunner(environment: fake.environment())
        let identity = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false"]
        for arguments in [
            ["init", "-q", "-b", "main"],
            ["commit", "-q", "--allow-empty", "-m", "First"],
            ["worktree", "add", "-q", "-b", "fix-login", "../fix-login"],
        ] {
            let output = await runner.run("git", ["-C", atlas] + identity + arguments)
            try #require(output?.succeeded == true)
        }
        var tools = Tools.unavailable
        tools.git = LiveGitClient(runner: runner)
        let mounts = FakeMounts()
        let scan = fake.scanModel(
            projectFolders: "\(fake.home.path)/Workspace",
            dependencies: Dependencies(tools: tools, mounts: mounts),
        )
        await scan.scanAndWait()
        let worktrees = WorktreesViewModel(
            scan: scan,
            preferences: Preferences(storage: fake.storage),
            finder: fake.finder,
        )
        let worktree = try #require(worktrees.current)
        #expect(worktree.wouldLose == nil)

        await worktrees.askToRemove(worktree)
        let question = try #require(worktrees.alert)
        worktrees.dismissAlert()
        // As macOS lists it, with symlinks resolved.
        let real = try #require(scan.policy?.safePath(worktree.path))
        mounts.mount(at: "\(real)/build/mnt")
        await worktrees.confirm(question)
        #expect(FileManager.default.fileExists(atPath: "\(folder)/.git"))
        #expect(worktrees.alert?.loss.mountedDisks == ["build/mnt"])
        #expect(worktrees.current?.wouldLose == "Another disk is mounted in it, build/mnt")
    }
}
