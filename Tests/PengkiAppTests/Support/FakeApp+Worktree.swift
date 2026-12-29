import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

extension FakeApp {
    /// A file nobody committed, in the worktree `appWithAWorktree` makes.
    var worktreeNotes: String {
        "\(self.home.path)/Workspace/fix-login/notes.txt"
    }

    /// The app scanned with git itself on this home: a repository, Atlas, and
    /// its worktree fix-login, which holds `worktreeNotes`.
    @MainActor
    func appWithAWorktree() async throws -> AppCoordinator {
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
        return await self.scannedApp(
            projectFolders: "\(self.home.path)/Workspace",
            git: LiveGitClient(runner: runner),
        )
    }
}
