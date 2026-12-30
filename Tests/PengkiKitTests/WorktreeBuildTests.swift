import Foundation // swiftlint:disable:this unused_import - needed for chmod
import Testing
@testable import PengkiKit

@Suite("Build folders in worktrees")
struct WorktreeBuildTests {
    private let builds = WorktreeBuilds()

    @Test(arguments: RepositorySearchTests.kinds + [(.xcodeBuilds, "build", "App.xcodeproj/project.pbxproj")])
    func `one in a worktree outside the project folders joins its item, with the worktree's name`(
        _ kind: (item: Item, folder: String, file: String),
    ) async throws {
        let home = self.builds.mac.home
        let projects = ["\(self.builds.worktree)/Tool", "\(self.builds.home)/Workspace/App"]
        for project in projects {
            home.touch("\(project)/\(kind.file)")
            home.fillXcodeBuild("\(project)/\(kind.folder)")
        }

        let engine = try self.builds.mac.engine(clock: self.builds.later)
        let (result, warnings) = try await self.builds.scan(kind.item, with: engine)
        let folders = projects.map { "\($0)/\(kind.folder)" }
        #expect(result.paths == folders)
        #expect(result.worktrees == [folders[0]: "feature"])
        #expect(result.kilobytes == folders.reduce(0) { $0 + SizeMeasurer().measure($1).kilobytes })
        #expect(result.location.hasSuffix(", in project folders and worktrees"))
        #expect(warnings.isEmpty)
        // The list of worktrees and every item's search share one answer.
        #expect(self.builds.mac.tools.log.calls.count { $0.contains("worktree list") } == 1)
    }

    @Test
    func `one changed in the last 2 hours stays and counts nothing, whatever dates it was given`() async throws {
        let folder = self.builds.build(in: self.builds.worktree)
        let own = self.builds.build(in: "\(self.builds.home)/Workspace/App")
        // As npm and tar date what they write.
        self.builds.mac.home.setModifiedThroughout(folder, Date(timeIntervalSince1970: 0))

        let (result, warnings) = try await self.builds.scan(with: self.builds.mac.engine())
        #expect(result.paths == [own])
        #expect(result.kilobytes == SizeMeasurer().measure(own).kilobytes)
        #expect(warnings == [
            "Skipped \(folder): it changed in the last 2 hours, so a build may be running in it.",
        ])
    }

    @Test
    func `the app gets one that just changed apart, with its size and when, and counts it nowhere`() async throws {
        let (engine, _, settled, recent) = try await self.builds.scanned()
        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.paths == [settled])
        #expect(result.kilobytes == SizeMeasurer().measure(settled).kilobytes)
        #expect(result.uncounted == [
            UncountedFolder(
                path: recent,
                kilobytes: SizeMeasurer().measure(recent).kilobytes,
                lastChange: FolderClock(after: recent).lastWholeSecond,
            ),
        ])
        #expect(result.worktrees == [recent: "feature"])
        #expect(result.folderKilobytes?.keys.sorted() == [settled])
        #expect(result.lastModified == result.folderLastModified?[settled])
        #expect(warnings.isEmpty)
    }

    @Test
    func `of those, the app hears of an archive and of a repository`() async throws {
        let home = self.builds.mac.home
        let cloned = self.builds.build(in: "\(self.builds.worktree)/Cloned")
        home.fill("\(cloned)/dependency/.git")
        let shipped = self.builds.build(in: "\(self.builds.worktree)/Shipped")
        home.fill("\(shipped)/App.xcarchive")

        let (result, warnings) = try await self.builds.scan(with: self.builds.mac.engine(listsKeptFolders: true))
        #expect(result.uncounted?.map(\.path) == [cloned, shipped])
        #expect(result.uncounted?.last?.archives.map(\.name) == ["App.xcarchive"])
        #expect(result.uncounted?.last?.lastChange != nil, "it changed just now too")
        #expect(result.uncounted?.first?.repository == "\(cloned)/dependency")
        #expect(result.keeps(.folder(cloned)))
        #expect(result.kept == [])
        #expect(warnings.isEmpty)
    }

    @Test
    func `one Pengki can't read all of stays, and says so`() async throws {
        let folder = self.builds.build(in: self.builds.worktree)
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        unsafe chmod("\(folder)/debug", 0)
        defer { unsafe chmod("\(folder)/debug", 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.paths.isEmpty)
        #expect(warnings == [
            "Skipped \(folder): Pengki couldn't look all through it for a git repository or an Xcode archive.",
        ])
    }

    @Test
    func `the checks of a project folder hold in a worktree`() async throws {
        let home = self.builds.mac.home
        let tracked = self.builds.build(in: "\(self.builds.worktree)/Tracked")
        home.git(["-C", self.builds.worktree, "add", "-f", "Tracked/.build"])
        let cloned = self.builds.build(in: "\(self.builds.worktree)/Cloned")
        home.fill("\(cloned)/dependency/.git")
        let shipped = self.builds.build(in: "\(self.builds.worktree)/Shipped")
        home.fill("\(shipped)/App.xcarchive")
        home.fill("\(self.builds.worktree)/NoManifest/.build")

        let engine = try self.builds.mac.engine(clock: self.builds.later)
        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.paths.isEmpty)
        #expect(warnings.sorted() == [
            "Skipped \(cloned): it holds a git repository, dependency.",
            "Skipped \(shipped): it holds an Xcode archive, App.xcarchive. Move the archive out to clean this folder.",
        ])
        #expect(home.exists(tracked))
    }

    @Test
    func `none is listed twice, wherever the worktree is`() async throws {
        let home = self.builds.home
        let worktree = self.builds.worktree
        let project = "\(home)/Workspace/App"
        let inProject = self.builds.fixture.add("\(project)/.agent/worktrees/inside", branch: "inside")
        let nested = self.builds.fixture.add("\(worktree)/.agent/worktrees/nested", branch: "nested")
        let inDerivedData = self.builds.fixture.add(
            "\(home)/\(FakeHome.derivedData)/App-x/Worktree",
            branch: "derived",
        )
        // Its build folder counts with the one around it.
        let inBuildFolder = self.builds.fixture.add("\(worktree)/node_modules/tool", branch: "tool")
        let own = [project, inProject, "\(worktree)/Projects/Mill"].map(self.builds.build)
        let others = [worktree, nested].map(self.builds.build)
        for folder in [inDerivedData, inBuildFolder] {
            self.builds.build(in: folder)
        }

        let engine = try self.builds.mac.engine(
            projects: ["\(home)/Workspace", "\(worktree)/Projects"],
            clock: self.builds.later,
        )
        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.paths == (own + others).sortedBytewise())
        #expect(result.worktrees == [others[0]: "feature", others[1]: "nested"])
        #expect(result.kilobytes == result.paths.reduce(0) { $0 + SizeMeasurer().measure($1).kilobytes })
        #expect(warnings.isEmpty)
    }

    @Test(arguments: ["XcodeOutput", "App/build/XcodeOutput"])
    func `what DerivedData has in a worktree counts there alone`(_ place: String) async throws {
        let home = self.builds.mac.home
        let output = "\(self.builds.worktree)/\(place)"
        self.builds.mac.tools.customDerivedData = output
        home.makeDerivedData("\(output)/App-abc", workspace: "/nowhere/App.xcodeproj", lastAccessed: nil)
        self.builds.build(in: "\(output)/App-abc/SourcePackages/checkouts/Dependency")
        home.touch("\(self.builds.worktree)/App/build.gradle")
        let own = self.builds.build(in: self.builds.worktree)

        let events = try await self.builds.mac.engine(clock: self.builds.later).scan().collected()
        #expect(events.result(.derivedData)?.paths == ["\(output)/App-abc"])
        #expect(events.result(.swiftpmBuilds)?.paths == [own])
        #expect(events.result(.gradleBuilds)?.paths == [])
    }

    @Test
    func `in Library, only a worktree in Caches counts with what is around it`() async throws {
        let library = "\(self.builds.home)/Library"
        let packages = "\(library)/Caches/Example/SourcePackages"
        let cached = self.builds.fixture.add("\(packages)/checkouts/Feature", branch: "cached")
        self.builds.build(in: cached)
        for name in ["repositories", "artifacts"] {
            self.builds.mac.home.fill("\(packages)/\(name)")
        }
        let agent = self.builds.fixture.add("\(library)/Application Support/Agent/task", branch: "task")
        let folder = self.builds.build(in: agent)

        let events = try await self.builds.mac.engine(clock: self.builds.later).scan().collected()
        #expect(events.result(.sourcePackages)?.paths == [packages])
        #expect(events.result(.swiftpmBuilds)?.paths == [folder])
    }

    @Test
    func `a worktree called build is searched, not taken for a build folder`() async throws {
        let worktree = self.builds.fixture.add("\(self.builds.home)/.agent/worktrees/build", branch: "build")
        let folder = self.builds.build(in: worktree)
        self.builds.mac.home.touch("\(self.builds.home)/.agent/worktrees/build.gradle")

        let engine = try self.builds.mac.engine(clock: self.builds.later)
        #expect(try await self.builds.scan(with: engine).result.paths == [folder])
        #expect(try await self.builds.scan(.gradleBuilds, with: engine).result.paths.isEmpty)
    }

    @Test
    func `a worktree git lists whose folder is gone is no error`() async throws {
        let home = self.builds.mac.home
        let locked = self.builds.fixture.add("\(self.builds.home)/.agent/worktrees/locked", branch: "locked")
        self.builds.fixture.git(["-C", self.builds.fixture.repository, "worktree", "lock", locked])
        for worktree in [locked, self.builds.worktree] {
            try FileManager.default.removeItem(atPath: worktree)
        }

        let (result, warnings) = try await self.builds.scan(with: self.builds.mac.engine(clock: self.builds.later))
        #expect(result.paths.isEmpty)
        #expect(result.sizeKnown)
        #expect(warnings.isEmpty)
        #expect(home.exists(self.builds.fixture.repository))
    }

    @Test(arguments: [
        (closed: "worktrees/feature", permissions: 0o600),
        (closed: "worktrees/feature", permissions: 0o300),
        (closed: "worktrees", permissions: 0o600),
    ], [false, true])
    func `a worktree that can't be opened isn't taken for one that is gone`(
        _ folder: (closed: String, permissions: mode_t),
        locked: Bool,
    ) async throws {
        self.builds.build(in: self.builds.worktree)
        if locked {
            self.builds.fixture.git([
                "-C", self.builds.fixture.repository, "worktree", "lock", self.builds.worktree,
            ])
        }
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        let closed = "\(self.builds.home)/.agent/\(folder.closed)"
        unsafe chmod(closed, folder.permissions)
        defer { unsafe chmod(closed, 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.paths.isEmpty)
        #expect(!result.sizeKnown)
        #expect(warnings == [
            "Couldn't open the worktree \(self.builds.worktree), so build folders in it may be missing.",
        ])
    }

    @Test
    func `one outside the home folder that can't be opened is none of Pengki's`() async throws {
        let outside = self.builds.fixture.add(self.builds.mac.home.outside("elsewhere"), branch: "elsewhere")
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        unsafe chmod(outside, 0)
        defer { unsafe chmod(outside, 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.sizeKnown)
        #expect(warnings.isEmpty)
    }

    @Test
    func `when git can't list the worktrees, the scan says folders may be missing`() async throws {
        self.builds.build(in: self.builds.worktree)
        self.builds.mac.tools.gitAnswer = { _, question in question == "worktree list" ? nil : "" }

        let (result, warnings) = try await self.builds.scan(with: self.builds.mac.engine(clock: self.builds.later))
        #expect(result.paths.isEmpty)
        #expect(!result.sizeKnown)
        #expect(warnings == [
            "Couldn't list the worktrees of \(self.builds.home)/Workspace/App, "
                + "so build folders in them may be missing.",
        ])
    }

    @Test
    func `pengki --run cleans them, but not one changed in the last 2 hours`() async {
        let home = self.builds.mac.home
        let folder = self.builds.build(in: self.builds.worktree)

        let kept = await self.builds.mac.run(["--run", "--yes"], as: .product)
        #expect(kept.standardError.contains("Skipped \(folder): it changed in the last 2 hours"))
        #expect(home.exists(folder))

        let cleaned = await self.builds.mac.run(["--run", "--yes"], as: .product, clock: self.builds.later)
        #expect(cleaned.status == 0)
        #expect(!home.exists(folder))
        #expect(home.exists("\(self.builds.worktree)/README"))
    }

    @Test
    func `devclean doesn't look in them, nor ask git for them`() async {
        self.builds.build(in: self.builds.worktree)
        let report = await self.builds.mac.devclean()
        #expect(report.output.contains(".build next to a Package.swift, in project folders\n"))
        #expect(!report.output.contains(".agent"))
        #expect(!self.builds.mac.tools.log.calls.contains { $0.contains("worktree list") })
    }
}
