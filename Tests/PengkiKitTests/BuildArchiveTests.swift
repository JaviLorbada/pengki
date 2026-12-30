import Foundation
import Testing
@testable import PengkiKit

/// A build folder that holds an Xcode archive is kept: it can be the only
/// copy of a build that shipped, and of the symbols that read its crashes. The
/// app lists it, apart from what counts. Run as devclean, the folders are the
/// script's.
@Suite("Build folders holding an Xcode archive")
struct BuildArchiveTests {
    static let kinds = RepositorySearchTests.kinds + [(item: Item.xcodeBuilds, folder: "build", file: "Package.swift")]

    private let advice = "Move the archive out to clean this folder."

    @Test(arguments: kinds, [false, true])
    func `an archive at any depth leaves the folder out, with a warning or in the app's list`(
        _ kind: (item: Item, folder: String, file: String),
        isApp: Bool,
    ) async throws {
        let mac = FakeMac()
        let p = mac.home.projects
        for project in ["Clean", "Nested", "Shipped"] {
            self.makeBuild(mac.home, "\(p)/\(project)", kind)
        }
        mac.home.fill("\(p)/Nested/\(kind.folder)/ios/archive/Runner.XCArchive/dSYMs")
        mac.home.fill("\(p)/Shipped/\(kind.folder)/App.xcarchive/dSYMs")

        let engine = try mac.engine(includeExtras: false, listsKeptFolders: isApp)
        let events = await engine.scan().collected()
        let result = try #require(events.result(kind.item))
        let projects = "\(engine.policy.homeReal)/Workspace"
        let clean = "\(projects)/Clean/\(kind.folder)"
        #expect(result.paths == [clean])
        #expect(result.kilobytes == SizeMeasurer().measure(clean).kilobytes)
        #expect(result.kept == [])
        let nested = "\(projects)/Nested/\(kind.folder)"
        let shipped = "\(projects)/Shipped/\(kind.folder)"
        let skipped = [
            "Skipped \(nested): it holds an Xcode archive, ios/archive/Runner.XCArchive. \(self.advice)",
            "Skipped \(shipped): it holds an Xcode archive, App.xcarchive. \(self.advice)",
        ]
        let listed = [
            self.uncounted(nested, "ios/archive/Runner.XCArchive"),
            self.uncounted(shipped, "App.xcarchive"),
        ]
        #expect(events.warnings == (isApp ? [] : skipped))
        #expect(result.uncounted == (isApp ? listed : nil))
    }

    @Test(arguments: [CleanMode.trash, .delete])
    func `an archive made since the scan keeps the folder whole`(mode: CleanMode) async throws {
        let mac = FakeMac()
        let project = "\(mac.home.projects)/App"
        self.makeBuild(mac.home, project, (.xcodeBuilds, "build", "Package.swift"))
        let engine = try mac.engine(includeExtras: false)
        let result = try #require(await engine.scan().collected().result(.xcodeBuilds))
        #expect(result.paths.count == 1)
        mac.home.fill("\(project)/build/App.xcarchive/dSYMs")

        let outcome = await engine.clean(result, mode: mode)

        let build = "\(engine.policy.homeReal)/Workspace/App/build"
        #expect(outcome.removed.isEmpty)
        #expect(outcome.skipped == [build])
        #expect(outcome.warnings == ["Skipped \(build): it holds an Xcode archive, App.xcarchive. \(self.advice)"])
        #expect(mac.home.isFile("\(project)/build/App.xcarchive/dSYMs/file"))
        #expect(mac.home.isDirectory("\(project)/build/XCBuildData"))
    }

    @Test
    func `a yes to the folder's git repository isn't one to an archive in it`() async throws {
        let mac = FakeMac()
        let project = "\(mac.home.projects)/App"
        self.makeBuild(mac.home, project, (.xcodeBuilds, "build", "Package.swift"))
        mac.home.fill("\(project)/build/A/.git")
        let engine = try mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try #require(await engine.scan().collected().result(.xcodeBuilds))
        #expect(result.kept?.count == 1)
        mac.home.fill("\(project)/build/B.xcarchive")

        let outcome = await engine.clean(result, mode: .trash)

        #expect(outcome.removed.isEmpty)
        #expect(mac.home.isDirectory("\(project)/build/B.xcarchive"))
        // A new scan names both, whichever of the two it meets first.
        let again = try #require(await engine.scan().collected().result(.xcodeBuilds))
        #expect(again.paths == [])
        #expect(again.kept == [])
        #expect(again.uncounted?.map(\.archives.count) == [1])
        #expect(again.uncounted?.first?.repository?.hasSuffix("/build/A") == true)
    }

    @Test
    func `one that doesn't say its day stays once another takes its place, until a new scan names that`() async throws {
        let mac = FakeMac()
        self.makeBuild(mac.home, "\(mac.home.projects)/App", (.xcodeBuilds, "build", "Package.swift"))
        let archive = mac.home.fill("\(mac.home.projects)/App/build/App.xcarchive")
        let engine = try mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try #require(await engine.scan().collected().result(.xcodeBuilds))
        let build = try #require(result.uncounted?.first?.path)
        try FileManager.default.removeItem(atPath: archive)
        mac.home.fill(archive)

        let kept = await engine.clean([.folder(build)], of: result, mode: .trash)
        #expect(kept.outcome.skipped == [build])
        #expect(mac.home.exists(archive))

        let again = try #require(await engine.scan().collected().result(.xcodeBuilds))
        let gone = await engine.clean([.folder(build)], of: again, mode: .trash)
        #expect(gone.cleaned == [.folder(build)])
        #expect(!mac.home.exists(archive))
    }

    @Test
    func `one Pengki can't look all through isn't listed in the app either, since it may hold more`() async throws {
        let mac = FakeMac()
        let build = "\(mac.home.projects)/App/build"
        self.makeBuild(mac.home, "\(mac.home.projects)/App", (.xcodeBuilds, "build", "Package.swift"))
        mac.home.fill("\(build)/App.xcarchive")
        unsafe chmod(mac.home.fill("\(build)/locked"), 0)
        defer { unsafe chmod("\(build)/locked", 0o755) }

        let events = try await mac.engine(includeExtras: false, listsKeptFolders: true).scan().collected()
        #expect(events.result(.xcodeBuilds)?.uncounted == [])
        #expect(events.warnings.map { $0.contains("couldn't look all through it") } == [true])
    }

    @Test
    func `a file or a link called like an archive keeps nothing`() async throws {
        let mac = FakeMac()
        let project = "\(mac.home.projects)/App"
        self.makeBuild(mac.home, project, (.xcodeBuilds, "build", "Package.swift"))
        mac.home.touch("\(project)/build/Notes.xcarchive")
        let archive = mac.home.path("Archives/App.xcarchive")
        mac.home.fill("\(archive)/dSYMs")
        mac.home.symlink(archive, at: "\(project)/build/Latest.xcarchive")

        let events = try await mac.engine(includeExtras: false).scan().collected()
        #expect(events.result(.xcodeBuilds)?.paths.count == 1)
        #expect(events.warnings.isEmpty)
    }

    @Test(arguments: [CommandName.product, .original])
    func `--run keeps the folder as pengki, and as devclean removes it as the script does`(
        command: CommandName,
    ) async {
        let mac = FakeMac()
        let project = "\(mac.home.projects)/App"
        self.makeBuild(mac.home, project, (.xcodeBuilds, "build", "Package.swift"))
        mac.home.fill("\(project)/build/App.xcarchive/dSYMs")

        let run = await mac.run(["--run", "--yes"], as: command)

        #expect(run.status == 0)
        #expect(mac.home.exists("\(project)/build/App.xcarchive") == (command == .product))
        #expect(run.standardError.contains("it holds an Xcode archive, App.xcarchive.") == (command == .product))
    }

    /// The folder at `path` as the app gets it, with `archive` in it.
    private func uncounted(_ path: String, _ archive: String) -> UncountedFolder {
        UncountedFolder(
            path: path,
            kilobytes: SizeMeasurer().measure(path).kilobytes,
            archives: [XcodeArchive(at: "\(path)/\(archive)")],
        )
    }

    /// A project folder with the file that makes `kind`'s folder one Pengki
    /// lists, and something built in it.
    private func makeBuild(_ home: FakeHome, _ project: String, _ kind: (item: Item, folder: String, file: String)) {
        home.touch("\(project)/\(kind.file)")
        home.fillXcodeBuild("\(project)/\(kind.folder)")
    }
}
