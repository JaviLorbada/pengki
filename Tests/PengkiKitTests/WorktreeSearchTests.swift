import Foundation
import Testing
@testable import PengkiKit

/// Which worktrees a scan goes through, wherever they are and whatever they
/// are called.
@Suite("The search through worktrees")
struct WorktreeSearchTests {
    private let builds = WorktreeBuilds()

    /// Where a worktree can be inside another folder of someone's.
    enum Place: CaseIterable {
        case project
        case worktree
    }

    private func outer(_ place: Place) -> String {
        place == .project ? "\(self.builds.home)/Workspace/App" : self.builds.worktree
    }

    @Test(arguments: RepositorySearchTests.kinds, Place.allCases)
    func `a worktree called like a build folder is gone through, not listed as one`(
        _ kind: (item: Item, folder: String, file: String),
        in place: Place,
    ) async throws {
        let home = self.builds.mac.home
        let inner = self.builds.fixture.add("\(self.outer(place))/\(kind.folder)", branch: "inner")
        home.touch("\(self.outer(place))/\(kind.file)")
        home.touch("\(inner)/Tool/\(kind.file)")
        let folder = home.fill("\(inner)/Tool/\(kind.folder)")

        let engine = try self.builds.mac.engine(listsKeptFolders: true, clock: self.builds.later)
        let (result, warnings) = try await self.builds.scan(kind.item, with: engine)
        #expect(result.paths == [folder])
        #expect(result.kept == [])
        #expect(result.worktrees == [folder: kind.folder].filter { _ in place == .worktree })
        #expect(warnings.isEmpty)
    }

    @Test(arguments: Place.allCases, [CleanMode.trash, .delete])
    func `a clean never takes a worktree for a build folder, though a saved scan listed it`(
        in place: Place,
        mode: CleanMode,
    ) async throws {
        let home = self.builds.mac.home
        let inner = self.builds.fixture.add("\(self.outer(place))/build", branch: "inner")
        home.touch("\(self.outer(place))/build.gradle")
        home.write("\(inner)/Work.swift", "not committed\n")
        let saved = ItemResult(
            item: .gradleBuilds,
            paths: [inner],
            kilobytes: 9,
            location: "",
            folderKilobytes: [inner: 9],
            kept: [KeptFolder(path: inner, repository: inner, kilobytes: 9)],
            worktrees: place == .worktree ? [inner: "feature"] : nil,
        )

        let outcome = try await self.builds.mac.engine(clock: self.builds.later).clean(saved, mode: mode)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings == ["Skipped \(inner): it is a git worktree."])
        #expect(home.exists("\(inner)/Work.swift"))
    }
}
