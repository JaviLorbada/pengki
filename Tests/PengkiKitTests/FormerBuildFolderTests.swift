import Synchronization
import System
import Testing
@testable import PengkiKit

/// What makes a folder a build folder is asked again right before it goes: with
/// the file beside it gone, no build may make it again.
@Suite("A build folder that isn't one any more")
struct FormerBuildFolderTests {
    struct Kind {
        let item: Item
        let folder: String
        /// What sits next to the folder, and what it holds.
        let project: String
        var output = "output"
    }

    static let kinds = [
        Kind(item: .swiftpmBuilds, folder: ".build", project: "Package.swift"),
        Kind(item: .xcodeBuilds, folder: "build", project: "Package.swift", output: "XCBuildData"),
        Kind(item: .gradleBuilds, folder: "build", project: "build.gradle"),
        Kind(item: .cocoapodsPods, folder: "Pods", project: "Podfile.lock"),
        Kind(item: .cargoBuilds, folder: "target", project: "Cargo.toml"),
        Kind(item: .nodeModules, folder: "node_modules", project: "package.json"),
    ]

    private let mac = FakeMac()
    private var project: String {
        self.mac.home.path("Code/App")
    }

    /// The scan of a project in a folder someone chose, through a link to it.
    private func scanned(
        _ kind: Kind,
        files: any FileSystemAccess = LiveFileSystem(),
    ) async throws -> (engine: Engine, result: ItemResult) {
        let home = self.mac.home
        home.touch("\(self.project)/\(kind.project)")
        home.fill("\(self.project)/\(kind.folder)/\(kind.output)")
        home.write("\(self.project)/\(kind.folder)/notes.txt", "by hand")
        home.symlink(home.path("Code"), at: home.path("Linked"))
        let engine = try self.mac.engine(projects: [home.path("Linked")], files: files)
        let result = try #require(await engine.scan().collected().result(kind.item))
        try #require(result.paths.count == 1)
        return (engine, result)
    }

    @Test(arguments: kinds)
    func `it stays once the project's file is gone, and says why`(kind: Kind) async throws {
        let (engine, result) = try await self.scanned(kind)
        try TreeRemover().remove("\(self.project)/\(kind.project)")

        let outcome = await engine.clean(result, mode: .delete)
        #expect(outcome.removed.isEmpty && outcome.skipped == result.paths)
        #expect(outcome.warnings
            == ["Skipped \(engine.policy.tilde(result.paths[0])): what makes it a build folder is gone."])
        #expect(self.mac.home.isFile("\(self.project)/\(kind.folder)/notes.txt"))
    }

    @Test(arguments: kinds)
    func `one that still is goes`(kind: Kind) async throws {
        let (engine, result) = try await self.scanned(kind)
        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.map(\.original) == result.paths && outcome.warnings.isEmpty)
        #expect(!self.mac.home.exists("\(self.project)/\(kind.folder)"))
    }

    @Test
    func `a second try takes the rest of one that lost what shows Xcode wrote it in the first`() async throws {
        let kind = Self.kinds[1]
        let folder = try #require(FileSystem.physicalDirectory(self.mac.home.fill("\(self.project)/\(kind.folder)")))
        let files = FlakyFileSystem(failing: [folder: .directoryNotEmpty], losing: [folder: kind.output])
        let (engine, result) = try await self.scanned(kind, files: files)

        let outcome = await engine.clean(result, mode: .delete)
        #expect(files.tries.withLock { $0 } == [folder, folder])
        #expect(outcome.removed.map(\.original) == [folder] && outcome.warnings.isEmpty)
        #expect(!self.mac.home.exists(folder))
    }
}
