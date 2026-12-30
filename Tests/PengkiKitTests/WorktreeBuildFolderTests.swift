import Foundation
import Testing
@testable import PengkiKit

/// A linked git worktree can have the name of a build folder, next to the
/// file that would make it one. It holds someone's work, so no item lists it
/// and no clean takes it.
@Suite("Worktrees called like a build folder")
struct WorktreeBuildFolderTests {
    private let mac = FakeMac()

    /// The items, with the folder each lists and the file next to it.
    static let kinds = RepositorySearchTests.kinds + [(item: .xcodeBuilds, folder: "build", file: "Package.swift")]

    /// Adds a worktree called `name` to a new project, with `file` next to it
    /// and work nobody committed in it. Returns its resolved path.
    private func addWorktree(_ name: String, beside file: String) throws -> String {
        let home = self.mac.home
        let app = "\(home.projects)/App"
        home.git(["init", "-q", app])
        home.git([
            "-C", app, "-c", "user.name=Test", "-c", "user.email=test@example.com",
            "commit", "-q", "--allow-empty", "-m", "Start",
        ])
        home.git(["-C", app, "worktree", "add", "-q", "-b", "feature", "\(app)/\(name)"])
        home.touch("\(app)/\(file)")
        home.write("\(app)/\(name)/Work.swift", "not committed\n")
        // What makes a `build` Xcode's.
        home.mkdir("\(app)/\(name)/XCBuildData")
        let worktree = try #require(FileSystem.physicalDirectory("\(app)/\(name)"))
        try #require(home.isFile("\(worktree)/.git"))
        return worktree
    }

    /// The row a scan of 0.14.0 saved for the worktree.
    private func savedRow(_ item: Item, _ worktree: String) -> ItemResult {
        ItemResult(
            item: item,
            paths: [worktree],
            kilobytes: 9,
            location: "",
            folderKilobytes: [worktree: 9],
            kept: [KeptFolder(path: worktree, repository: worktree, kilobytes: 9)],
        )
    }

    @Test(arguments: kinds, [true, false])
    func `a scan goes through one, and lists only the build folders inside`(
        _ kind: (item: Item, folder: String, file: String),
        listsKeptFolders: Bool,
    ) async throws {
        let home = self.mac.home
        let worktree = try self.addWorktree(kind.folder, beside: kind.file)
        home.touch("\(worktree)/Tool/\(kind.file)")
        let inside = home.fill("\(worktree)/Tool/\(kind.folder)")
        home.mkdir("\(inside)/XCBuildData")

        let engine = try self.mac.engine(includeExtras: false, listsKeptFolders: listsKeptFolders)
        let events = await engine.scan().collected()
        let result = try #require(events.result(kind.item))
        #expect(result.paths == [inside])
        #expect(result.kept == [])
        #expect(events.warnings.isEmpty)
    }

    @Test(arguments: kinds, [CleanMode.trash, .delete])
    func `a clean leaves one alone, though a saved scan listed it`(
        _ kind: (item: Item, folder: String, file: String),
        mode: CleanMode,
    ) async throws {
        let worktree = try self.addWorktree(kind.folder, beside: kind.file)

        let engine = try self.mac.engine(listsKeptFolders: true)
        let outcome = await engine.clean(self.savedRow(kind.item, worktree), mode: mode)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.skipped == [worktree])
        #expect(outcome.warnings == ["Skipped \(worktree): it is a git worktree."])
        #expect(self.mac.home.isFile("\(worktree)/Work.swift"))
    }

    @Test(arguments: [true, false])
    func `a folder whose .git can't be read may be one, so it stays, with a warning`(
        listsKeptFolders: Bool,
    ) async throws {
        let worktree = try self.addWorktree("build", beside: "build.gradle")
        unsafe chmod("\(worktree)/.git", 0)
        let warning = "Skipped \(worktree): Pengki couldn't read its .git, so it may be a git worktree."

        let engine = try self.mac.engine(includeExtras: false, listsKeptFolders: listsKeptFolders)
        let events = await engine.scan().collected()
        let result = try #require(events.result(.gradleBuilds))
        #expect(result.paths == [])
        #expect(result.kept == [])
        #expect(events.warnings == [warning])

        let outcome = await engine.clean(self.savedRow(.gradleBuilds, worktree), mode: .delete)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings == [warning])
        #expect(self.mac.home.isFile("\(worktree)/Work.swift"))
    }
}
