import Foundation
import Synchronization
import Testing
@testable import PengkiKit

@Suite("Cleaning a folder Xcode didn't make")
struct UnrecognizedFolderCleanTests {
    private let mac = FakeMac()
    private var home: FakeHome {
        self.mac.home
    }

    /// `Developer`, chosen as Xcode's location: a build folder beside a
    /// project in git and a folder of notes.
    init() {
        self.mac.tools.customDerivedData = self.home.path("Developer")
        self.home.makeDerivedData(
            self.home.path("Developer/App-abc"),
            workspace: self.home.path("Workspace/App/App.xcodeproj"),
            lastAccessed: nil,
        )
        self.home.mkdir(self.home.path("Developer/MyApp/.git"))
        self.home.fill(self.home.path("Developer/Notes/Old"))
    }

    private func scanned() async throws -> (Engine, ItemResult) {
        let engine = try self.mac.engine(includeExtras: false)
        return try (engine, #require(await engine.scan().collected().result(.derivedData)))
    }

    private func folder(_ name: String, in result: ItemResult) throws -> UnrecognizedFolder {
        try #require(result.unrecognized?.first { FileSystem.basename($0.path) == name })
    }

    /// What the question said, of the folder that is there now.
    private func told(_ repository: RepositoryFinding, of folder: UnrecognizedFolder) -> FolderCheck {
        FolderCheck(repository: repository, id: FileID(folder.path))
    }

    private func left() -> [String] {
        FileSystem.childNames(self.home.path("Developer")).sortedBytewise()
    }

    @Test(arguments: [("MyApp", RepositoryFinding.found(itself: true, inside: [])), ("Notes", .notFound)])
    func `it goes alone to the Trash, and Put Back returns it to its list only`(
        name: String,
        told: RepositoryFinding,
    ) async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder(name, in: result)
        // Without a size for each folder, the item's own must not pass for this one's.
        var unmeasured = result
        unmeasured.folderKilobytes = nil

        let outcome = await engine.clean(folder, of: unmeasured, told: self.told(told, of: folder))
        #expect(self.left() == ["App-abc", "MyApp", "Notes"].filter { $0 != name })
        #expect(outcome.removed.map(\.original) == [folder.path])
        #expect(outcome.canPutBack)
        #expect(outcome.warnings.isEmpty)
        let line = try #require(outcome.line(of: result, by: .app, at: Date()))
        #expect(line.kilobytes == nil, "a scan doesn't measure it, so nobody knows")

        let after = result.removing(folder)
        #expect(after.unrecognized == result.unrecognized?.filter { $0 != folder })
        #expect(after.paths == result.paths)
        #expect(after.kilobytes == result.kilobytes)

        #expect(await engine.putBack(outcome).restored == [folder.path])
        #expect(self.left() == ["App-abc", "MyApp", "Notes"])
        #expect(after.restoring(folder) == result)
        #expect(result.restoring(folder) == result)
    }

    @Test(arguments: [true, false])
    func `one that already was a repository, bare or with its disk missing, can go`(isBare: Bool) async throws {
        let path = self.home.path("Developer/Notes")
        if isBare {
            self.home.git(["init", "-q", "--bare", path])
        } else {
            self.home.symlink("/Volumes/Gone/Notes.git", at: "\(path)/.git")
        }
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)
        #expect(folder.isRepository)
        let told = await engine.check(folder)
        #expect(await engine.clean(folder, of: result, told: told).removed.map(\.original) == [folder.path])
    }

    @Test(arguments: ["Developer/App-abc", "Developer/Notes/Old", "Developer", "Workspace"])
    func `a folder the scan didn't list stays`(path: String) async throws {
        self.home.mkdir(self.home.path("Workspace"))
        let (engine, result) = try await self.scanned()
        let folder = UnrecognizedFolder(path: "\(engine.policy.homeReal)/\(path)", isRepository: false)

        let outcome = await engine.clean(folder, of: result, told: self.told(.notFound, of: folder))
        #expect(outcome.skipped == [folder.path])
        #expect(outcome.removed.isEmpty)
        #expect(self.home.isDirectory(self.home.path(path)))
    }

    @Test
    func `one that turned into a link, or whose location did, stays`() async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)
        let notes = self.home.path("Developer/Notes")
        try FileManager.default.moveItem(atPath: notes, toPath: self.home.path("Moved"))
        self.home.symlink(self.home.path("Moved"), at: notes)
        #expect(await engine.clean(folder, of: result, told: self.told(.notFound, of: folder)).skipped == [folder.path])
        #expect(self.home.isSymlink(notes))

        let developer = self.home.path("Developer")
        try FileManager.default.moveItem(atPath: developer, toPath: self.home.path("Elsewhere"))
        self.home.symlink(self.home.path("Elsewhere"), at: developer)
        let app = try self.folder("MyApp", in: result)
        #expect(await engine.clean(app, of: result, told: self.told(.found(itself: true, inside: []), of: app))
            .skipped == [app.path])
        #expect(self.home.isDirectory(self.home.path("Elsewhere/MyApp")))
    }

    /// The shapes a repository takes: with a `.git`, with a link to one on a
    /// disk that's missing, bare, and further inside.
    @Test(arguments: [
        ("folder", "became a git repository"),
        ("link", "became a git repository"),
        ("bare", "became a git repository"),
        ("inside", "Old/client"),
    ])
    func `one where a git repository turned up since the question stays, and says so`(
        shape: String,
        why: String,
    ) async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)
        #expect(await engine.check(folder).repository == .notFound)
        switch shape {
        case "folder":
            self.home.mkdir("\(folder.path)/.git")
        case "link":
            self.home.symlink("/Volumes/Gone/Notes.git", at: "\(folder.path)/.git")
        case "bare":
            self.home.git(["init", "-q", "--bare", folder.path])
        default:
            self.home.mkdir("\(folder.path)/Old/client/.git")
        }

        let outcome = await engine.clean(folder, of: result, told: self.told(.notFound, of: folder))
        #expect(outcome.skipped == [folder.path])
        #expect(outcome.warnings.contains { $0.contains(why) && $0.contains("since Pengki asked") })
        #expect(self.left().contains("Notes"))
    }

    /// The checks read all of it, which takes a moment.
    @Test(arguments: ["replaced", "repository", "archive"])
    func `one that is replaced, or gets what never goes, while it is checked stays`(change: String) async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)
        self.home.mkdir(self.home.path("Developer/.git"))
        var tools = engine.tools
        tools.git = HookedGit { [home] in
            switch change {
            case "replaced":
                try? FileManager.default.removeItem(atPath: folder.path)
                home.fill("\(folder.path)/New")
            case "repository":
                home.mkdir("\(folder.path)/.git")
            default:
                home.fill("\(folder.path)/App.xcarchive")
            }
        }

        let outcome = try await Engine(config: engine.config, tools: tools).clean(
            folder,
            of: result,
            told: self.told(.notFound, of: folder),
        )
        #expect(outcome.skipped == [folder.path])
        #expect(self.home.isDirectory(folder.path))
    }

    @Test
    func `one that can't go is tried once, as only the first try is checked`() async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)
        let tries = Mutex<[String]>([])
        var tools = engine.tools
        tools.trash = RefusingTrash { path in
            tries.withLock { $0.append(path) }
        }

        let outcome = try await Engine(config: engine.config, tools: tools).clean(
            folder,
            of: result,
            told: self.told(.notFound, of: folder),
        )
        #expect(outcome.failed == [folder.path])
        #expect(tries.withLock { $0 } == [folder.path])
    }

    @Test
    func `one the question couldn't look all through stays, even once it can be read`() async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)

        let outcome = await engine.clean(folder, of: result, told: self.told(.unknown, of: folder))
        #expect(outcome.skipped == [folder.path])
        #expect(outcome.warnings.contains { $0.contains("couldn't look all through it") })
        #expect(self.left().contains("Notes"))
    }

    @Test
    func `one the question told of doesn't let another go that turned up beside it`() async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)
        self.home.mkdir(self.home.path("Developer/Notes/Old/client/.git"))
        let told = await engine.check(folder)
        self.home.mkdir(self.home.path("Developer/Notes/Old/server/.git"))

        let outcome = await engine.clean(folder, of: result, told: told)
        #expect(outcome.skipped == [folder.path])
        #expect(outcome.warnings.contains { $0.contains("since Pengki asked, Old/server.") })
        #expect(self.left().contains("Notes"))
    }

    @Test(arguments: [RepositoryFinding.found(itself: true, inside: []), .found(itself: false, inside: ["Old/client"])])
    func `one goes when the question told of its repository`(told: RepositoryFinding) async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)
        self.home.mkdir(self.home.path(
            told == .found(itself: true, inside: [])
                ? "Developer/Notes/.git"
                : "Developer/Notes/Old/client/.git",
        ))

        #expect(await engine.clean(folder, of: result, told: self.told(told, of: folder))
            .removed
            .map(\.original) == [folder.path])
        #expect(!self.left().contains("Notes"))
    }

    @Test
    func `one already gone leaves nothing to do`() async throws {
        let (engine, result) = try await self.scanned()
        let folder = try self.folder("Notes", in: result)
        try FileManager.default.removeItem(atPath: self.home.path("Developer/Notes"))
        let outcome = await engine.clean(folder, of: result, told: self.told(.notFound, of: folder))
        #expect(outcome.gone == [folder.path])
        #expect(outcome.foundNothing)
    }

    @Test
    func `a cancelled scan checks no more folders`() async throws {
        let (engine, _) = try await self.scanned()
        let asked = Mutex(0)
        self.home.mkdir(self.home.path("Developer/.git"))
        var tools = engine.tools
        tools.git = HookedGit {
            asked.withLock { $0 += 1 }
        }
        let context = ScanContext(
            config: engine.config,
            policy: engine.policy,
            dependencies: Dependencies(tools: tools),
            roots: [],
            measurer: engine.measurer,
            warn: { _ in },
        )
        let scan = Task {
            while !Task.isCancelled {
                await Task.yield()
            }
            return await DerivedDataScanner().scan(in: context) { _ in }
        }
        scan.cancel()
        _ = await scan.value
        #expect(asked.withLock { $0 } == 0)
    }
}
