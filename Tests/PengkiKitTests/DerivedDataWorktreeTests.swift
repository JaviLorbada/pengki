import Foundation
import Testing
@testable import PengkiKit

/// A project's DerivedData has the clones of its packages. One with the
/// commits of a git worktree stays, and only that project.
@Suite("A project in DerivedData with a worktree's commits")
struct DerivedDataWorktreeTests {
    private let mac = FakeMac()
    /// The worktree, outside DerivedData.
    private let fix: String
    private let home: String

    init() {
        self.home = FileSystem.resolved(self.mac.home.home)
        self.fix = "\(self.home)/Fix"
    }

    /// DerivedData with the projects Atlas and Kite, whose checkout is the
    /// repository given back, in the default place or a `custom` one.
    private func makeProjects(custom: Bool = false) -> (folder: String, checkout: WorktreeFixture) {
        let folder = "\(self.home)/\(custom ? "Builds" : FakeHome.derivedData)"
        self.mac.tools.customDerivedData = custom ? folder : ""
        self.mac.home.fill("\(folder)/ModuleCache.noindex")
        let letters = String(repeating: "a", count: 28)
        for project in ["Atlas", "Kite"] {
            self.mac.home.makeDerivedData(
                "\(folder)/\(project)-\(letters)",
                workspace: "\(self.home)/Workspace/\(project)/\(project).xcodeproj",
                lastAccessed: nil,
            )
        }
        let checkout = "\(folder)/Kite-\(letters)/SourcePackages/checkouts/parser"
        return (folder, WorktreeFixture(self.mac.home, at: checkout))
    }

    private func project(_ checkout: WorktreeFixture) -> String {
        FileSystem.dirname(FileSystem.dirname(FileSystem.dirname(checkout.repository)))
    }

    private func warning(_ checkout: WorktreeFixture) -> String {
        "Skipped \(self.project(checkout)): it has the commits of a git worktree, \(self.fix)."
    }

    private func scan(with engine: Engine) async throws -> (result: ItemResult, warnings: [String]) {
        let events = await engine.scan().collected()
        return try (#require(events.result(.derivedData)), events.warnings)
    }

    @Test(arguments: [false, true])
    func `pengki keeps that project, names the worktree, and cleans the rest`(custom: Bool) async throws {
        let (folder, checkout) = self.makeProjects(custom: custom)
        let engine = try self.mac.engine(includeExtras: false)
        #expect(try await self.scan(with: engine).warnings == [])

        checkout.add(self.fix, branch: "fix")
        let (result, warnings) = try await self.scan(with: engine)
        #expect(warnings == [self.warning(checkout)])
        #expect(result.derivedData?.projects.map(\.name) == ["Atlas/Atlas"])
        #expect(result.kilobytes == result.derivedData?.totalKilobytes)

        #expect(await engine.clean(result, mode: .delete).warnings == [])
        #expect(FileSystem.childNames(folder) == [FileSystem.basename(self.project(checkout))])
        #expect(self.mac.home.exists("\(checkout.repository)/.git/worktrees/Fix"))
    }

    @Test(arguments: [false, true])
    func `the app lists it as kept, and cleans it with the rest once someone said so`(custom: Bool) async throws {
        let (folder, checkout) = self.makeProjects(custom: custom)
        checkout.add(self.fix, branch: "fix")
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let (result, warnings) = try await self.scan(with: app)
        #expect(warnings == [])
        #expect(result.kept?.map(\.path) == [self.project(checkout)])
        #expect(result.kept?.first?.worktrees == [self.fix])
        #expect(result.kept?.first?.kilobytes == result.kilobytes(of: .folder(self.project(checkout))))

        #expect(await app.clean(result, mode: .trash).warnings == [])
        #expect(FileSystem.childNames(folder).isEmpty)
    }

    @Test(arguments: [false, true])
    func `one that got a worktree since the scan stays alone, and the rest can come back`(custom: Bool) async throws {
        let (folder, checkout) = self.makeProjects(custom: custom)
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try await self.scan(with: app).result
        checkout.add(self.fix, branch: "fix")
        let kite = ItemPart.folder(self.project(checkout))

        let picked = await app.clean([kite], of: result, mode: .trash)
        #expect(picked.cleaned.isEmpty)
        #expect(picked.outcome.warnings == [self.warning(checkout)])

        let outcome = await app.clean(result, mode: .trash)
        #expect(outcome.skipped == [self.project(checkout)])
        #expect(outcome.gone == [])
        #expect(outcome.warnings == [self.warning(checkout)])
        let some = try #require(PartsCleanOutcome(outcome, of: result))
        let left = result.removing(some.cleaned)
        #expect(left.kilobytes == result.kilobytes(of: kite))
        #expect(left.derivedData?.projects.map(\.name) == ["Kite/Kite"])

        let line = try #require(outcome.line(of: result, by: .app, at: Date()))
        #expect(line.kilobytes == result.kilobytes - left.kilobytes)
        let restored = await some.restored(by: app.putBack(outcome))
        #expect(left.restoring(restored, from: result) == result)
        #expect(FileSystem.childNames(folder).count == 3)
    }

    @Test(arguments: [false, true])
    func `once cleaned it isn't kept any more, and Put Back lists it again`(custom: Bool) async throws {
        let (_, checkout) = self.makeProjects(custom: custom)
        checkout.add(self.fix, branch: "fix")
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try await self.scan(with: app).result
        #expect(result.emptied.kept == [])

        let kite = await app.clean([.folder(self.project(checkout))], of: result, mode: .trash)
        let left = result.removing(kite.cleaned)
        #expect(left.kept == [])
        #expect(await left.restoring(kite.restored(by: app.putBack(kite.outcome)), from: result) == result)
    }

    @Test
    func `a project made since the scan stays too, and a warning says why`() async throws {
        let (folder, _) = self.makeProjects()
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try await self.scan(with: app).result
        let orbit = WorktreeFixture(self.mac.home, at: "\(folder)/Orbit/SourcePackages/checkouts/parser")
        orbit.add(self.fix, branch: "fix")

        let outcome = await app.clean(result, mode: .trash)
        #expect(outcome.skipped == ["\(folder)/Orbit"])
        #expect(outcome.warnings == [self.warning(orbit)])
        #expect(FileSystem.childNames(folder) == ["Orbit"])
    }

    @Test
    func `one that can't be read stays, since a worktree's commits may be in it`() async throws {
        let (folder, checkout) = self.makeProjects()
        let kite = self.project(checkout)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: kite)
        let (result, warnings) = try await self.scan(with: self.mac.engine(includeExtras: false))
        #expect(warnings == ["Skipped \(kite): Pengki couldn't look all through it for git worktrees."])
        #expect(result.derivedData?.projects.map(\.name) == ["Atlas/Atlas"])
        #expect(!result.paths.contains(kite) && !result.paths.contains(folder))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: kite)
    }

    /// Each folder in it is asked about, so all of them have to be known.
    @Test
    func `DerivedData that can't be listed stays whole, in the scan and in the clean`() async throws {
        let (folder, checkout) = self.makeProjects()
        checkout.add(self.fix, branch: "fix")
        let warning = "Skipped \(folder): Pengki couldn't look all through it for git worktrees."
        let files = FlakyFileSystem(unlisted: [folder])
        for listsKeptFolders in [false, true] {
            let engine = try self.mac.engine(includeExtras: false, listsKeptFolders: listsKeptFolders, files: files)
            let (result, warnings) = try await self.scan(with: engine)
            #expect(result.paths == [])
            #expect(warnings == [warning])
        }

        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try await self.scan(with: app).result
        let unlisting = try self.mac.engine(includeExtras: false, listsKeptFolders: true, files: files)
        let outcome = await unlisting.clean(result, mode: .delete)
        #expect(outcome.skipped == [folder])
        #expect(outcome.warnings == [warning])
        #expect(FileSystem.childNames(folder).count == 3)
    }

    @Test
    func `a project whose worktrees can't be listed stays, in the clean too`() async throws {
        let (folder, checkout) = self.makeProjects()
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try await self.scan(with: app).result
        checkout.add(self.fix, branch: "fix")

        let files = FlakyFileSystem(unlisted: ["\(checkout.repository)/.git/worktrees"])
        let unlisting = try self.mac.engine(includeExtras: false, listsKeptFolders: true, files: files)
        let kite = self.project(checkout)
        let outcome = await unlisting.clean(result, mode: .delete)
        #expect(outcome.skipped == [kite])
        #expect(outcome.warnings == ["Skipped \(kite): Pengki couldn't look all through it for git worktrees."])
        #expect(FileSystem.childNames(folder) == [FileSystem.basename(kite)])
    }

    @Test
    func `packages for every project, in a folder of their own there, are kept with the rest it is in`() async throws {
        let folder = "\(self.home)/\(FakeHome.derivedData)"
        let checkout = WorktreeFixture(self.mac.home, at: "\(folder)/SourcePackages/checkouts/parser")
        checkout.add(self.fix, branch: "fix")
        self.mac.home.fill("\(folder)/ModuleCache.noindex")

        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try await self.scan(with: app).result
        #expect(result.kept?.map(\.path) == ["\(folder)/SourcePackages"])
        #expect(result.keeps(.other))
        #expect(!result.keeps(.moduleCache))

        let rest = result.removing([.other])
        #expect(rest.kept == [])
        #expect(rest.restoring([.other], from: result) == result)
    }

    @Test
    func `a shared cache that can't be read is kept as what it is, not with the rest`() async throws {
        let (folder, _) = self.makeProjects()
        let cache = "\(folder)/ModuleCache.noindex"
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: cache)
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try await self.scan(with: app).result
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: cache)
        #expect(result.kept?.map(\.path) == [cache])
        #expect(result.keeps(.moduleCache))
        #expect(!result.keeps(.other))
        #expect(result.listed(.folder(cache)) == .moduleCache)
    }

    @Test
    func `devclean takes DerivedData whole, as the script does`() async {
        let (folder, checkout) = self.makeProjects()
        checkout.add(self.fix, branch: "fix")
        let unlisted = await self.mac.devclean(files: FlakyFileSystem(unlisted: [folder]))
        #expect(!unlisted.output.contains("Skipped"))
        #expect(await self.mac.devclean("--run", "--yes").status == 0)
        #expect(!self.mac.home.exists(folder))
    }
}
