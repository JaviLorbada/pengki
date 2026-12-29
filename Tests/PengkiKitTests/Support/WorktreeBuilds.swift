import Foundation
@testable import PengkiKit

/// A Mac with a repository in its project folder, and a worktree of it in a
/// hidden folder of its own, as coding agents keep them.
struct WorktreeBuilds {
    let mac = FakeMac()
    let fixture: WorktreeFixture
    /// The home folder, resolved, as a scan names what is in it.
    let home: String
    /// The worktree, called `feature`.
    let worktree: String

    init() {
        self.fixture = WorktreeFixture(self.mac.home)
        self.home = FileSystem.physicalDirectory(self.mac.home.home) ?? self.mac.home.home
        self.worktree = "\(self.home)/.agent/worktrees/feature"
        self.fixture.add(self.worktree, branch: "feature")
    }

    /// A package's build folder in `project`, next to its manifest.
    @discardableResult
    func build(in project: String) -> String {
        self.mac.home.touch("\(project)/Package.swift")
        self.mac.home.fill("\(project)/.build/debug/App.build")
        return "\(project)/.build"
    }

    /// A clock two days on, when nothing in the fake home is new.
    var later: FixedClock {
        FixedClock(date: Date(timeIntervalSinceNow: 2 * 86400))
    }

    /// A clock two hours after the last change in `folder`: what changes in it
    /// from now on is new.
    func settled(_ folder: String) -> FixedClock {
        FixedClock(date: FolderClock(after: folder).settled)
    }

    /// The SwiftPM item as a scan that found only `folder`, in the worktree,
    /// would leave it.
    func result(of folder: String) -> ItemResult {
        let kilobytes = SizeMeasurer().measure(folder).kilobytes
        return ItemResult(
            item: .swiftpmBuilds,
            paths: [folder],
            kilobytes: kilobytes,
            location: "",
            folderKilobytes: [folder: kilobytes],
            worktrees: [folder: "feature"],
        )
    }

    /// A scan, the app's, that finds one build folder that counts, in the
    /// project folder, and one that just changed, in the worktree.
    func scanned() async throws -> (engine: Engine, result: ItemResult, settled: String, recent: String) {
        let settled = self.build(in: "\(self.home)/Workspace/App")
        let recent = self.build(in: self.worktree)
        let engine = try self.mac.engine(listsKeptFolders: true)
        return try await (engine, self.scan(with: engine).result, settled, recent)
    }

    /// What a scan says of an item, SwiftPM's build folders unless told, and
    /// all it warned of.
    func scan(
        _ item: Item = .swiftpmBuilds,
        with engine: Engine,
    ) async throws -> (result: ItemResult, warnings: [String]) {
        let events = await engine.scan().collected()
        guard let result = events.result(item) else {
            throw CancellationError()
        }

        return (result, events.warnings)
    }
}
