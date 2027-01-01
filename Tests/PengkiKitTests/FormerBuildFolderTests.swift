import Foundation // swiftlint:disable:this unused_import - needed for chmod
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

    private func warning(_ folder: String, in engine: Engine) -> String {
        "Skipped \(engine.policy.tilde(folder)): Pengki can't find what makes it a build folder any more."
    }

    @Test(arguments: kinds)
    func `it stays once the project's file is gone, and says why`(kind: Kind) async throws {
        let (engine, result) = try await self.scanned(kind)
        try TreeRemover().remove("\(self.project)/\(kind.project)")

        let outcome = await engine.clean(result, mode: .delete)
        #expect(outcome.removed.isEmpty && outcome.skipped == result.paths)
        #expect(outcome.warnings == [self.warning(result.paths[0], in: engine)])
        #expect(self.mac.home.isFile("\(self.project)/\(kind.folder)/notes.txt"))
    }

    @Test(arguments: kinds)
    func `one that still is goes`(kind: Kind) async throws {
        let (engine, result) = try await self.scanned(kind)
        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.map(\.original) == result.paths && outcome.warnings.isEmpty)
        #expect(!self.mac.home.exists("\(self.project)/\(kind.folder)"))
    }

    /// What shows that Xcode wrote one is inside it: unread isn't gone.
    @Test(arguments: kinds)
    func `one whose names can't be read by then stays, and says so`(kind: Kind) async throws {
        let (engine, result) = try await self.scanned(kind)
        let folder = result.paths[0]
        unsafe chmod(folder, 0o300)
        defer { unsafe chmod(folder, 0o755) }

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.isEmpty && outcome.skipped == [folder])
        #expect(outcome.warnings.map { $0.contains("Pengki couldn't look all through it") } == [true])
        #expect(self.mac.home.isFile("\(self.project)/\(kind.folder)/notes.txt"))
    }

    /// Its project may still be there: only its name can't be read.
    @Test
    func `one beside a project that can't be found by then stays, and isn't said to be without one`() async throws {
        let (engine, result) = try await self.scanned(
            Kind(item: .xcodeBuilds, folder: "build", project: "App.xcodeproj", output: "XCBuildData"),
        )
        unsafe chmod(self.project, 0o300)
        defer { unsafe chmod(self.project, 0o755) }

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.isEmpty && outcome.skipped == result.paths)
        #expect(outcome.warnings == [self.warning(result.paths[0], in: engine)])
        #expect(!outcome.warnings.contains { $0.contains("gone") })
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
