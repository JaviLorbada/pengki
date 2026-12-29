import Foundation
import Synchronization
import System
import Testing
@testable import PengkiKit

@Suite("Cleaning build folders in worktrees")
struct WorktreeBuildCleanTests {
    private let builds = WorktreeBuilds()

    @Test(arguments: [CleanMode.trash, .delete])
    func `only the build folder goes, and the worktree keeps its work`(_ mode: CleanMode) async throws {
        let home = self.builds.mac.home
        let folder = self.builds.build(in: self.builds.worktree)
        home.write("\(self.builds.worktree)/notes.txt", "draft\n")
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        let result = self.builds.result(of: folder)

        let outcome = await engine.clean(result, mode: mode)
        #expect(outcome.removed.map(\.original) == [folder])
        #expect(outcome.warnings.isEmpty)
        #expect(!home.exists(folder))
        #expect(FileSystem.childNames(self.builds.worktree).sorted()
            == [".git", ".gitignore", "Package.swift", "README", "notes.txt"])
    }

    @Test
    func `one put back can be cleaned again: moving it is no change in it`() async throws {
        let folder = self.builds.build(in: self.builds.worktree)
        let engine = try self.builds.mac.engine(clock: self.builds.aDay(after: folder))
        let result = self.builds.result(of: folder)
        try await Task.sleep(for: .milliseconds(20))

        let outcome = await engine.clean(result, mode: .trash)
        #expect(await engine.putBack(outcome).restored == [folder])
        // The numbers put back without a scan still say whose folder it is.
        let parts: Set<ItemPart> = [.folder(folder)]
        #expect(result.removing(parts).worktrees?.isEmpty == true)
        #expect(result.removing(parts).restoring(parts, from: result) == result)
        #expect(await engine.clean(result, mode: .trash).removed.map(\.original) == [folder])
    }

    @Test
    func `one a build started in since the scan stays`() async throws {
        let folder = self.builds.build(in: self.builds.worktree)
        let engine = try self.builds.mac.engine(clock: self.builds.aDay(after: folder))
        let result = self.builds.result(of: folder)
        try await Task.sleep(for: .milliseconds(20))
        self.builds.mac.home.touch("\(folder)/debug/App.build/new.o")

        let outcome = await engine.clean(result, mode: .delete)
        self.expectStays(folder, outcome, because: "it changed in the last day, so a build may be running in it")
    }

    @Test
    func `one that is no build folder any more, or not only that, stays`() async throws {
        let home = self.builds.mac.home
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        let folder = self.builds.build(in: self.builds.worktree)
        let result = self.builds.result(of: folder)

        home.fill("\(folder)/dependency/.git")
        await self.expectStays(
            folder,
            engine.clean(result, mode: .delete),
            because: "it holds a git repository, dependency",
        )
        try FileManager.default.removeItem(atPath: "\(folder)/dependency")

        home.fill("\(folder)/App.xcarchive")
        await self.expectStays(
            folder,
            engine.clean(result, mode: .delete),
            because: "it holds an Xcode archive, App.xcarchive. Move the archive out to clean this folder",
        )
        try FileManager.default.removeItem(atPath: "\(folder)/App.xcarchive")

        home.git(["-C", self.builds.worktree, "add", "-f", ".build"])
        await self.expectStays(folder, engine.clean(result, mode: .delete), because: "git tracks files in it")
        home.git(["-C", self.builds.worktree, "rm", "-r", "-q", "--cached", ".build"])

        try FileManager.default.removeItem(atPath: "\(self.builds.worktree)/Package.swift")
        await self.expectStays(
            folder,
            engine.clean(result, mode: .delete),
            because: "what makes it a build folder is gone",
        )
    }

    @Test
    func `one that couldn't go isn't tried again, as a build may hold it`() async throws {
        let folder = self.builds.build(in: self.builds.worktree)
        let files = FlakyFileSystem(failing: [folder: .directoryNotEmpty])
        let engine = try self.builds.mac.engine(files: files, clock: self.builds.later)
        let result = self.builds.result(of: folder)

        let outcome = await engine.clean(result, mode: .delete)
        #expect(files.tries.withLock { $0 } == [folder])
        #expect(outcome.failed == [folder])
        #expect(outcome.reasons == [folder: .directoryNotEmpty])
    }

    private func expectStays(_ folder: String, _ outcome: CleanOutcome, because reason: String) {
        #expect(outcome.skipped == [folder])
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings == ["Skipped \(folder): \(reason)."])
        #expect(FileSystem.isDirectory(folder))
    }
}
