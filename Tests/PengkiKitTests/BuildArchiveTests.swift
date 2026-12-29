import Testing
@testable import PengkiKit

/// A build folder that holds an Xcode archive is kept: it can be the only
/// copy of a build that shipped, and of the symbols that read its crashes.
/// Run as devclean, the folders are the script's.
@Suite("Build folders holding an Xcode archive")
struct BuildArchiveTests {
    static let kinds = RepositorySearchTests.kinds + [(item: Item.xcodeBuilds, folder: "build", file: "Package.swift")]

    private let advice = "Move the archive out to clean this folder."

    @Test(arguments: kinds, [false, true])
    func `an archive at any depth leaves the folder out with a warning, in the app too`(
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
        #expect(events.warnings == [
            "Skipped \(projects)/Nested/\(kind.folder): it holds an Xcode archive, ios/archive/Runner.XCArchive. "
                + self.advice,
            "Skipped \(projects)/Shipped/\(kind.folder): it holds an Xcode archive, App.xcarchive. \(self.advice)",
        ])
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
        // Nor does a new scan list it, whichever of the two it meets first.
        let again = try #require(await engine.scan().collected().result(.xcodeBuilds))
        #expect(again.paths == [])
        #expect(again.kept == [])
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

    /// A project folder with the file that makes `kind`'s folder one Pengki
    /// lists, and something built in it.
    private func makeBuild(_ home: FakeHome, _ project: String, _ kind: (item: Item, folder: String, file: String)) {
        home.touch("\(project)/\(kind.file)")
        home.fillXcodeBuild("\(project)/\(kind.folder)")
    }
}
