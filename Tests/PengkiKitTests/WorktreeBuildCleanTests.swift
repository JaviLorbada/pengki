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
        let engine = try self.builds.mac.engine(clock: self.builds.settled(folder))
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
        let engine = try self.builds.mac.engine(clock: self.builds.settled(folder))
        let result = self.builds.result(of: folder)
        try await Task.sleep(for: .milliseconds(20))
        self.builds.mac.home.touch("\(folder)/debug/App.build/new.o")

        let outcome = await engine.clean(result, mode: .delete)
        self.expectStays(folder, outcome, because: "it changed in the last 2 hours, so a build may be running in it")
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `one that had just changed at the scan goes only picked by itself`(_ mode: CleanMode) async throws {
        let home = self.builds.mac.home
        let (engine, result, settled, recent) = try await self.builds.scanned()

        let whole = await engine.clean(result, mode: mode)
        #expect(whole.removed.map(\.original) == [settled])
        #expect(home.exists(recent))
        let every = await engine.clean(Set(result.parts), of: result, mode: mode)
        #expect(every.outcome.gone == [settled])
        #expect(home.exists(recent))

        let left = result.emptied
        #expect(left.uncounted == result.uncounted)
        let picked = await engine.clean([.folder(recent)], of: left, mode: mode)
        #expect(picked.cleaned == [.folder(recent)])
        #expect(!home.exists(recent))
        #expect(home.exists("\(self.builds.worktree)/README"))
    }

    @Test
    func `its size never counts, gone or put back`() async throws {
        let (engine, result, settled, recent) = try await self.builds.scanned()
        let parts: Set<ItemPart> = [.folder(settled), .folder(recent)]
        #expect(result.kilobytes(of: .folder(recent)) > 0)
        #expect(result.countedKilobytes(of: parts) == result.kilobytes)

        let outcome = await engine.clean([.folder(recent)], of: result, mode: .trash)
        let left = result.removing(outcome.cleaned)
        #expect(left.kilobytes == result.kilobytes)
        #expect(left.uncounted == [])
        #expect(left.worktrees == [:])

        let restored = await outcome.restored(by: engine.putBack(outcome.outcome))
        #expect(left.restoring(restored, from: result) == result)
        #expect(result.removing(parts).kilobytes == 0)
        #expect(result.removing(parts).restoring(parts, from: result) == result)
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `in the record it counts as the rest does, gone and put back`(_ mode: CleanMode) async throws {
        let (engine, result, settled, recent) = try await self.builds.scanned()
        let kilobytes = result.kilobytes + result.kilobytes(of: .folder(recent))
        let outcome = await engine.clean([.folder(settled), .folder(recent)], of: result, mode: mode).outcome

        let line = try #require(outcome.line(of: result, by: .app, at: Date()))
        #expect(line.kilobytes == kilobytes)
        #expect(!line.atLeast)
        #expect(line.to == (mode == .trash ? .trash : .forGood))
        let back = await outcome.lines(for: engine.putBack(outcome), by: .app, at: Date())
        #expect(back.map(\.change) == (mode == .trash ? [-kilobytes] : []))
    }

    @Test
    func `while deleting, its bytes are told from those the item's size had`() async throws {
        let (engine, result, settled, recent) = try await self.builds.scanned()
        #expect(recent < settled, "it goes first")
        let reports = Mutex<[DeleteProgress]>([])
        _ = await engine.clean([.folder(settled), .folder(recent)], of: result, mode: .delete) { progress in
            reports.withLock { $0.append(progress) }
        }

        let all = reports.withLock { $0 }
        #expect(all.first?.countedBytes == 0)
        #expect(all.last?.countedBytes == result.kilobytes * 1024)
        #expect(all.last?.removedBytes == (result.kilobytes + result.kilobytes(of: .folder(recent))) * 1024)
    }

    @Test
    func `picked by itself, it stays for what the question didn't name`() async throws {
        let home = self.builds.mac.home
        let (engine, result, _, recent) = try await self.builds.scanned()
        home.fill("\(recent)/dependency/.git")
        let cloned = await engine.clean([.folder(recent)], of: result, mode: .delete)
        self.expectStays(recent, cloned.outcome, because: "it holds a git repository, dependency")

        home.fill("\(recent)/App.xcarchive")
        let shipped = await engine.clean([.folder(recent)], of: result, mode: .delete)
        self.expectStays(
            recent,
            shipped.outcome,
            because: "it holds an Xcode archive, App.xcarchive. Move the archive out to clean this folder",
        )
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
            because: "Pengki can't find what makes it a build folder any more",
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
