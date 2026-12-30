import Foundation
import Testing
@testable import PengkiKit

/// Which worktrees a scan goes through, wherever they are and whatever they
/// are called.
@Suite("The search through worktrees")
struct WorktreeSearchTests {
    private let builds = WorktreeBuilds()

    /// Where a worktree can be inside another folder of someone's.
    enum Place: CaseIterable {
        case project
        case worktree
    }

    private func outer(_ place: Place) -> String {
        place == .project ? "\(self.builds.home)/Workspace/App" : self.builds.worktree
    }

    @Test(arguments: RepositorySearchTests.kinds, Place.allCases)
    func `a worktree called like a build folder is gone through, not listed as one`(
        _ kind: (item: Item, folder: String, file: String),
        in place: Place,
    ) async throws {
        let home = self.builds.mac.home
        let inner = self.builds.fixture.add("\(self.outer(place))/\(kind.folder)", branch: "inner")
        home.touch("\(self.outer(place))/\(kind.file)")
        home.touch("\(inner)/Tool/\(kind.file)")
        let folder = home.fill("\(inner)/Tool/\(kind.folder)")

        let engine = try self.builds.mac.engine(listsKeptFolders: true, clock: self.builds.later)
        let (result, warnings) = try await self.builds.scan(kind.item, with: engine)
        #expect(result.paths == [folder])
        #expect(result.kept == [])
        #expect(result.worktrees == [folder: kind.folder].filter { _ in place == .worktree })
        #expect(warnings.isEmpty)
    }

    @Test(arguments: Place.allCases, [CleanMode.trash, .delete])
    func `a clean never takes a worktree for a build folder, though a saved scan listed it`(
        in place: Place,
        mode: CleanMode,
    ) async throws {
        let home = self.builds.mac.home
        let inner = self.builds.fixture.add("\(self.outer(place))/build", branch: "inner")
        home.touch("\(self.outer(place))/build.gradle")
        home.write("\(inner)/Work.swift", "not committed\n")
        let saved = ItemResult(
            item: .gradleBuilds,
            paths: [inner],
            kilobytes: 9,
            location: "",
            folderKilobytes: [inner: 9],
            kept: [KeptFolder(path: inner, repository: inner, kilobytes: 9)],
            worktrees: place == .worktree ? [inner: "feature"] : nil,
        )

        let outcome = try await self.builds.mac.engine(clock: self.builds.later).clean(saved, mode: mode)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings == ["Skipped \(inner): it is a git worktree."])
        #expect(home.exists("\(inner)/Work.swift"))
    }

    @Test(arguments: Place.allCases)
    func `one whose .git can't be read may be a worktree, so it stays, in a scan and in a clean`(
        in place: Place,
    ) async throws {
        let home = self.builds.mac.home
        let inner = self.builds.fixture.add("\(self.outer(place))/build", branch: "inner")
        home.touch("\(self.outer(place))/build.gradle")
        home.write("\(inner)/Work.swift", "not committed\n")
        unsafe chmod("\(inner)/.git", 0)
        let engine = try self.builds.mac.engine(listsKeptFolders: true, clock: self.builds.later)
        let warning = "Skipped \(inner): Pengki couldn't read its .git, so it may be a git worktree."

        let (result, warnings) = try await self.builds.scan(.gradleBuilds, with: engine)
        #expect(result.paths == [])
        #expect(result.kept == [])
        #expect(warnings == [warning])

        let saved = ItemResult(
            item: .gradleBuilds,
            paths: [inner],
            kilobytes: 9,
            location: "",
            kept: [KeptFolder(path: inner, repository: inner, kilobytes: 9)],
        )
        let outcome = await engine.clean(saved, mode: .delete)
        #expect(outcome.removed.isEmpty)
        #expect(outcome.warnings == [warning])
        #expect(home.exists("\(inner)/Work.swift"))
    }

    @Test(arguments: ["Disk/Caches", ".agent/worktrees/feature/Caches"])
    func `one in Caches counts with the cache around it, also when Caches is a link`(to target: String) async throws {
        let caches = "\(self.builds.home)/Library/Caches"
        let elsewhere = "\(self.builds.home)/\(target)"
        try? FileManager.default.removeItem(atPath: caches)
        self.builds.mac.home.symlink(elsewhere, at: caches)
        let cached = self.builds.fixture.add("\(elsewhere)/org.swift.swiftpm/feature", branch: "cached")
        self.builds.build(in: cached)

        let events = try await self.builds.mac.engine(clock: self.builds.later).scan().collected()
        #expect(events.result(.swiftpmCache)?.paths == ["\(elsewhere)/org.swift.swiftpm"])
        #expect(events.result(.swiftpmBuilds)?.paths == [])
    }

    @Test(arguments: [
        (place: "Library/Caches/Example", hides: false),
        (place: "\(FakeHome.derivedData)/App-x", hides: false),
        (place: "Workspace/App", hides: true),
    ])
    func `one that can't be opened hides build folders only where a search would go`(
        _ closed: (place: String, hides: Bool),
    ) async throws {
        let worktree = self.builds.fixture.add("\(self.builds.home)/\(closed.place)/Closed", branch: "closed")
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        unsafe chmod(worktree, 0)
        defer { unsafe chmod(worktree, 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.sizeKnown == !closed.hides)
        #expect(warnings == (closed.hides
                ? ["Couldn't open the worktree \(worktree), so build folders in it may be missing."]
                : []))
    }

    @Test
    func `one that can't be opened is told by where it is, not by the link git knows it by`() async throws {
        let caches = "\(self.builds.home)/Library/Caches"
        let elsewhere = "\(self.builds.home)/Disk"
        self.builds.fixture.add("\(caches)/Example/Closed", branch: "closed")
        try FileManager.default.moveItem(atPath: caches, toPath: elsewhere)
        self.builds.mac.home.symlink(elsewhere, at: caches)
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        unsafe chmod("\(elsewhere)/Example/Closed", 0)
        defer { unsafe chmod("\(elsewhere)/Example/Closed", 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.sizeKnown)
        #expect(warnings.isEmpty)
    }

    @Test
    func `a folder in one that can't be opened may hide build folders`() async throws {
        let closed = "\(self.builds.worktree)/Closed"
        self.builds.build(in: closed)
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        unsafe chmod(closed, 0)
        defer { unsafe chmod(closed, 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(!result.sizeKnown)
        #expect(warnings == ["Couldn't open \(closed), so build folders in it may be missing."])
    }

    @Test(arguments: ["Workspace/Here/.git", "Elsewhere"])
    func `one that can't lead to its repository may hide the others`(_ closed: String) async throws {
        let repository = WorktreeFixture(self.builds.mac.home, at: "\(self.builds.home)/Elsewhere/Tool")
        let here = repository.add("\(self.builds.home)/Workspace/Here", branch: "here")
        let folder = self.builds.build(in: repository.add("\(self.builds.home)/.agent/worktrees/tool", branch: "tool"))
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        #expect(try await self.builds.scan(with: engine).result.paths == [folder])
        unsafe chmod("\(self.builds.home)/\(closed)", 0)
        defer { unsafe chmod("\(self.builds.home)/\(closed)", 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(!result.sizeKnown)
        #expect(warnings == [
            "Couldn't tell which repository \(here) belongs to, so build folders in its worktrees may be missing.",
        ])
    }

    @Test
    func `one whose folder in the repository is closed still leads there`() async throws {
        let repository = WorktreeFixture(self.builds.mac.home, at: "\(self.builds.home)/Elsewhere/Tool")
        repository.add("\(self.builds.home)/Workspace/Here", branch: "here")
        let folder = self.builds.build(in: repository.add("\(self.builds.home)/.agent/worktrees/tool", branch: "tool"))
        let engine = try self.builds.mac.engine(clock: self.builds.later)
        let closed = "\(repository.repository)/.git/worktrees/Here"
        unsafe chmod(closed, 0)
        defer { unsafe chmod(closed, 0o755) }

        let (result, warnings) = try await self.builds.scan(with: engine)
        #expect(result.paths == [folder])
        #expect(warnings.isEmpty)
    }

    @Test
    func `when git can't list them, one that shares another repository may miss some, and a broken one none`()
        async throws
    {
        let projects = "\(self.builds.home)/Workspace"
        self.builds.mac.home.write("\(projects)/Shared/.git/commondir", "../../../Elsewhere/.git\n")
        self.builds.mac.home.mkdir("\(projects)/Broken/.git")
        self.builds.mac.tools.gitAnswer = { _, question in question == "worktree list" ? nil : "" }

        let (_, warnings) = try await self.builds.scan(with: self.builds.mac.engine(clock: self.builds.later))
        #expect(warnings.sorted() == ["App", "Shared"].map {
            "Couldn't list the worktrees of \(projects)/\($0), so build folders in them may be missing."
        })
        let own = RepositoryFolder(path: "\(projects)/Broken")
        #expect(!own.mayMissLinkedWorktrees(environment: [:]))
        #expect(own.mayMissLinkedWorktrees(environment: ["GIT_COMMON_DIR": "/elsewhere"]))
    }
}
