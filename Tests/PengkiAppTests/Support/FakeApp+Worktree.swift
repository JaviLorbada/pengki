import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

extension FakeApp {
    /// A file nobody committed, in the worktree `makeWorktree` makes.
    var worktreeNotes: String {
        "\(self.home.path)/Workspace/fix-login/notes.txt"
    }

    /// The app scanned with git itself on this home, and a worktree, which is
    /// outside the project folders when they are `Workspace/Atlas`.
    @MainActor
    func appWithAWorktree(projectFolders: String = "Workspace") async throws -> AppCoordinator {
        let git = try await self.makeWorktree()
        return await self.scannedApp(projectFolders: "\(self.home.path)/\(projectFolders)", git: git)
    }

    /// A scan on its own that listed a worktree with git itself, and moves to
    /// a Trash in the temp folder.
    @MainActor
    func scanModelWithAWorktree() async throws -> ScanModel {
        var tools = Tools.unavailable
        tools.trash = FolderTrash(folder: "\(self.home.root)/Trash")
        tools.git = try await self.makeWorktree()
        let scan = self.scanModel(
            projectFolders: "\(self.home.path)/Workspace",
            dependencies: Dependencies(tools: tools),
        )
        await scan.scanAndWait()
        return scan
    }

    /// Makes a repository, Atlas, and its worktree fix-login, which holds
    /// `worktreeNotes`. The git that works on this home.
    private func makeWorktree() async throws -> LiveGitClient {
        let atlas = "\(self.home.path)/Workspace/Atlas"
        FileManager.default.makeFolder(atlas)
        let runner = LiveProcessRunner(environment: self.environment())
        let identity = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false"]
        for arguments in [
            ["init", "-q", "-b", "main"],
            ["commit", "-q", "--allow-empty", "-m", "First"],
            ["worktree", "add", "-q", "-b", "fix-login", "../fix-login"],
        ] {
            let output = await runner.run("git", ["-C", atlas] + identity + arguments)
            try #require(output?.succeeded == true)
        }
        FileManager.default.createFile(atPath: self.worktreeNotes, contents: Data("draft".utf8))
        return LiveGitClient(runner: runner)
    }
}
