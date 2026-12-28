import Foundation
import Testing
@testable import PengkiKit

/// The Trash goes by a path, as the checks before it do, so another folder
/// can take that path in between. What nobody checked goes back, and stays.
@Suite("Another folder taking a path as it goes to the Trash")
struct SwappedFolderTests {
    private let mac = FakeMac()
    private var home: FakeHome {
        self.mac.home
    }

    private var trash: FolderTrash {
        FolderTrash(folder: self.mac.tools.trashFolder)
    }

    /// The npm cache, scanned, and a `Notes` folder Xcode didn't make.
    private func scanned(_ item: Item) async throws -> (Engine, ItemResult) {
        self.mac.tools.customDerivedData = self.home.path("Developer")
        self.home.fill(self.home.path("Developer/Notes/Old"))
        self.home.fill(self.home.path(".npm/_cacache"))
        let engine = try self.mac.engine()
        return try (engine, #require(await engine.scan().collected().result(item)))
    }

    private func engine(_ engine: Engine, trash: HookedTrash) throws -> Engine {
        var tools = engine.tools
        tools.trash = trash
        return try Engine(config: engine.config, tools: tools)
    }

    /// Puts another folder at `path`, with a `New` in it.
    private func swap(_ path: String, keepingOld: Bool = true) throws {
        if keepingOld {
            try FileManager.default.moveItem(atPath: path, toPath: self.home.path("Moved away"))
        } else {
            try FileManager.default.removeItem(atPath: path)
        }
        self.home.fill("\(path)/New")
    }

    private func expectStays(_ path: String, _ outcome: CleanOutcome) {
        #expect(outcome.removed.isEmpty)
        #expect(outcome.skipped == [path])
        #expect(outcome.warnings.count == 1)
        #expect(outcome.warnings.contains { $0.contains("another folder took its place") })
        #expect(self.home.isDirectory("\(path)/New"))
        #expect(FileSystem.childNames(self.mac.tools.trashFolder).isEmpty)
    }

    @Test(arguments: [true, false])
    func `one that takes it right before the move goes back, and counts as kept`(keepingOld: Bool) async throws {
        let (scan, result) = try await self.scanned(.npmCache)
        let engine = try self.engine(scan, trash: HookedTrash(trash: self.trash, onTrash: {
            try self.swap($0, keepingOld: keepingOld)
        }))

        let outcome = await engine.clean(result, mode: .trash)
        try self.expectStays(#require(result.paths.first), outcome)
        #expect(!outcome.canPutBack)
    }

    @Test
    func `one that takes it while git is asked goes back too`() async throws {
        self.home.git(["init", "-q", self.home.projects])
        self.home.touch("\(self.home.projects)/App/Package.swift")
        self.home.fill("\(self.home.projects)/App/.build/debug")
        let (scan, result) = try await self.scanned(.swiftpmBuilds)
        let path = try #require(result.paths.first)
        var tools = scan.tools
        tools.git = HookedGit {
            if !self.home.exists("\(path)/New") {
                try? self.swap(path)
            }
        }

        let outcome = try await Engine(config: scan.config, tools: tools).clean(result, mode: .trash)
        self.expectStays(path, outcome)
    }

    @Test
    func `one that takes a picked folder's path goes back`() async throws {
        let (scan, result) = try await self.scanned(.derivedData)
        let folder = try #require(result.unrecognized?.first)
        let engine = try self.engine(scan, trash: HookedTrash(trash: self.trash, onTrash: { try self.swap($0) }))

        let outcome = await engine.clean(folder, of: result, told: engine.check(folder))
        self.expectStays(folder.path, outcome)
    }

    /// Between the picked folder's own checks and the clean's.
    @Test
    func `one that isn't the picked folder the question told of never goes`() async throws {
        let (engine, result) = try await self.scanned(.derivedData)
        let folder = try #require(result.unrecognized?.first)
        let asked = await OtherFolders(folder, told: engine.check(folder))
        try self.swap(folder.path)

        var alone = result
        alone.paths = [folder.path]
        let outcome = await engine.clean(alone, others: asked, triesAgain: false, mode: .trash, progress: nil)
        self.expectStays(folder.path, outcome)
    }

    /// Deleting for good has no look at what went, so this is its last one.
    @Test(arguments: [true, false])
    func `one that takes the path after a clean noted the folder there stays`(isPicked: Bool) async throws {
        let (engine, result) = try await self.scanned(.derivedData)
        let folder = try #require(result.unrecognized?.first)
        let others = await isPicked
            ? OtherFolders(folder, told: engine.check(folder))
            : OtherFolders([folder.path])
        let noted = try #require(FileID(folder.path))
        try self.swap(folder.path)

        let files = engine.dependencies.files
        #expect(others.reasonToKeep(folder.path, id: noted, files: files, policy: engine.policy) != nil)
    }

    @Test
    func `one that can't go back stays in the Trash, and the warning says where`() async throws {
        let (scan, result) = try await self.scanned(.npmCache)
        let engine = try self.engine(scan, trash: HookedTrash(
            trash: self.trash,
            onTrash: { try self.swap($0) },
            onMoved: { [home] in home.fill("\($0)/Newer") },
        ))

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.skipped == result.paths)
        #expect(outcome.warnings.count == 1)
        #expect(outcome.warnings.contains { $0.contains("another folder took its place") })
        #expect(outcome.warnings.contains { $0.contains("is in the Trash: ~/.Trash/_cacache") })
        #expect(self.home.isDirectory(self.home.path(".Trash/_cacache/New")))
        #expect(self.home.isDirectory(self.home.path(".npm/_cacache/Newer")))
    }

    @Test
    func `one gone from the Trash before it could go back isn't said to be there`() async throws {
        let (scan, result) = try await self.scanned(.npmCache)
        let engine = try self.engine(scan, trash: HookedTrash(
            trash: self.trash,
            onTrash: { try self.swap($0) },
            onPutBack: { try FileManager.default.removeItem(atPath: $0) },
        ))

        let outcome = await engine.clean(result, mode: .trash)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.skipped == result.paths)
        #expect(outcome.warnings.count == 1)
        #expect(outcome.warnings.contains { $0.contains("The Trash last had it here: ~/.Trash/_cacache") })
    }

    @Test
    func `one in a Trash that can't be read any more isn't said to be gone`() async throws {
        let (scan, result) = try await self.scanned(.npmCache)
        let folder = self.mac.tools.trashFolder
        defer { unsafe chmod(folder, 0o755) }
        let engine = try self.engine(scan, trash: HookedTrash(
            trash: self.trash,
            onTrash: { try self.swap($0) },
            onPutBack: { _ in unsafe chmod(folder, 0) },
        ))

        let outcome = await engine.clean(result, mode: .trash)
        unsafe chmod(folder, 0o755)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.skipped == result.paths)
        #expect(outcome.warnings.count == 1)
        #expect(outcome.warnings.contains { $0.contains("The Trash last had it here: ~/.Trash/_cacache") })
        #expect(self.home.isDirectory("\(folder)/_cacache/New"))
    }

    @Test
    func `only a volume that keeps IDs tells one folder from another`() {
        var status = stat()
        status.st_dev = 1
        status.st_ino = 1
        let approved = FileID(status)
        #expect(!approved.isAnother(than: approved, keepsIDs: true))

        status.st_ino = 2
        #expect(approved.isAnother(than: FileID(status), keepsIDs: true))
        #expect(!approved.isAnother(than: FileID(status), keepsIDs: false))

        // A copy, on another volume.
        status.st_dev = 2
        #expect(!approved.isAnother(than: FileID(status), keepsIDs: true))
    }
}
