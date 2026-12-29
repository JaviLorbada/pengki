import System
import Testing
@testable import PengkiKit

/// A build folder Pengki can't look all through is kept: what it can't read
/// may be an Xcode archive or a git repository.
@Suite("Build folders that can't be looked all through")
struct UnsearchedBuildFolderTests {
    private let mac = FakeMac()

    private var build: String {
        "\(self.mac.home.projects)/App/build"
    }

    private func makeBuild() {
        self.mac.home.touch("\(self.mac.home.projects)/App/Package.swift")
        self.mac.home.fillXcodeBuild(self.build)
    }

    private func warning(_ engine: Engine) -> String {
        "Skipped \(engine.policy.homeReal)/Workspace/App/build: Pengki couldn't look all through it for a git "
            + "repository or an Xcode archive."
    }

    @Test(arguments: HiddenArchive.Obstacle.allCases, [false, true])
    func `a scan leaves the folder out and says why, in the app too`(
        obstacle: HiddenArchive.Obstacle,
        isApp: Bool,
    ) async throws {
        self.makeBuild()
        let hidden = HiddenArchive(in: self.build, behind: obstacle)
        defer { hidden.close() }

        let engine = try self.mac.engine(includeExtras: false, listsKeptFolders: isApp)
        let events = await engine.scan().collected()
        let result = try #require(events.result(.xcodeBuilds))
        #expect(result.paths == [])
        #expect(result.kilobytes == 0)
        #expect(result.kept == [])
        #expect(events.warnings == [self.warning(engine)])
    }

    @Test(arguments: HiddenArchive.Obstacle.allCases, [CleanMode.trash, .delete])
    func `one that can't be since the scan stays whole`(
        obstacle: HiddenArchive.Obstacle,
        mode: CleanMode,
    ) async throws {
        self.makeBuild()
        let engine = try self.mac.engine(includeExtras: false)
        let result = try #require(await engine.scan().collected().result(.xcodeBuilds))
        #expect(result.paths.count == 1)
        let hidden = HiddenArchive(in: self.build, behind: obstacle)
        defer { hidden.close() }

        let outcome = await engine.clean(result, mode: mode)

        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings == [self.warning(engine)])
        #expect(hidden.hasItsFile)
        #expect(self.mac.home.isFile("\(self.build)/App.build/file"))
    }

    @Test
    func `a repository found is the reason pengki gives, and a yes to it in the app isn't one to the rest`(
    ) async throws {
        self.makeBuild()
        self.mac.home.fill("\(self.build)/A/.git")
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try #require(await app.scan().collected().result(.xcodeBuilds))
        #expect(result.kept?.count == 1)
        let hidden = HiddenArchive(in: self.build, behind: .noPermission)
        defer { hidden.close() }

        #expect(await app.clean(result, mode: .trash).warnings == [self.warning(app)])
        #expect(await app.scan().collected().warnings == [self.warning(app)])
        let tool = await self.mac.run(["--run", "--yes"], as: .product)
        #expect(tool.standardError.contains("it holds a git repository, A."))
        #expect(!tool.standardError.contains("look all through"))
        #expect(self.mac.home.isDirectory("\(self.build)/A/.git"))
    }

    @Test(arguments: [CommandName.product, .original])
    func `--run keeps the folder as pengki, and as devclean removes it as the script does`(
        command: CommandName,
    ) async {
        self.makeBuild()
        let hidden = HiddenArchive(in: self.build, behind: .longPath)
        defer { hidden.close() }

        let run = await self.mac.run(["--run", "--yes"], as: command)

        #expect(run.status == 0)
        #expect(hidden.hasItsFile == (command == .product))
        #expect(self.mac.home.exists(self.build) == (command == .product))
        #expect(run.standardError.contains("couldn't look all through it") == (command == .product))
    }

    @Test
    func `something gone before the walk gets to it is no reason, and a walk that broke off is`() {
        func reasons(_ entries: [(level: Int, kind: FileTree.Kind, error: Errno?)]) -> KeepReasons {
            entries.reduce(into: KeepReasons()) { reasons, entry in
                let entry = FileTree.Entry(
                    path: "/build/x",
                    name: "x",
                    level: entry.level,
                    kind: entry.kind,
                    error: entry.error,
                )
                _ = reasons.note(entry, in: "/build", search: RepositorySearch())
            }
        }
        let gone: [(Int, FileTree.Kind, Errno?)] = [
            (0, .directory, nil),
            (1, .error, .noSuchFileOrDirectory),
            (1, .unreadable, .noSuchFileOrDirectory),
        ]
        #expect(reasons(gone + [(0, .directoryPost, nil)]).sawAll)
        #expect(!reasons(gone).sawAll)
        #expect(!reasons(gone + [(1, .error, .ioError), (0, .directoryPost, nil)]).sawAll)
        #expect(reasons([(0, .error, .noSuchFileOrDirectory)]).sawAll, "the folder itself is gone")
    }
}
