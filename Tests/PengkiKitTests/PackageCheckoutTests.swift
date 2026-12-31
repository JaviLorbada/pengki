import Foundation
import Testing
@testable import PengkiKit

/// SwiftPM clones a package again, but not the commits of a worktree someone
/// made from its checkout: git keeps those in the checkout.
@Suite("A package checkout with a worktree elsewhere")
struct PackageCheckoutTests {
    private let mac = FakeMac()
    private let build: String
    private let checkout: WorktreeFixture
    /// Where the worktree is, outside the project.
    private let fix: String

    init() {
        let home = self.mac.home
        self.build = "\(FileSystem.resolved(home.projects))/App/.build"
        self.fix = home.path("Fix")
        home.touch("\(home.projects)/App/Package.swift")
        let core = WorktreeFixture(home, at: home.path("Core"))
        let library = WorktreeFixture(home, at: home.path("Library"))
        self.checkout = WorktreeFixture(home, at: "\(self.build)/checkouts/parser")
        self.checkout.git(["clone", "-q", "--bare", self.checkout.repository, self.clone])
        let submodule = ["-c", "protocol.file.allow=always", "submodule", "--quiet"]
        let add = ["add", "--name", "Vendor/HEAD/Core", core.repository, "Core"]
        library.git(["-C", library.repository] + submodule + add)
        library.commit(in: library.repository, "Add Core")
        self.checkout.git(["-C", self.checkout.repository] + submodule + ["add", library.repository, "Library"])
        self.checkout.git(["-C", self.checkout.repository] + submodule + ["update", "--init", "--recursive"])
    }

    /// The bare clone the checkout is from.
    private var clone: String {
        "\(self.build)/repositories/parser-09d89c53"
    }

    private func scan(with engine: Engine) async throws -> ItemResult {
        try #require(await engine.scan().collected().result(.swiftpmBuilds))
    }

    /// A submodule's worktree keeps the checkout around it.
    @Test(arguments: [
        ("checkouts/parser", "checkouts/parser"), ("checkouts/parser/Library", "checkouts/parser"),
        ("repositories/parser-09d89c53", "repositories/parser-09d89c53"),
    ])
    func `it counts as a repository while the worktree is there`(clone: String, kept: String) async throws {
        let engine = try self.mac.engine(listsKeptFolders: true)
        #expect(try await self.scan(with: engine).kept == [])

        self.checkout.git(["-C", "\(self.build)/\(clone)", "worktree", "add", "-q", "-b", "fix", self.fix])
        #expect(try await self.scan(with: engine).kept?.map(\.repository) == ["\(self.build)/\(kept)"])

        self.checkout.git(["-C", "\(self.build)/\(clone)", "worktree", "remove", self.fix])
        #expect(try await self.scan(with: engine).kept == [])
    }

    /// Finder leaves one in a folder someone opens, and git passes over it.
    @Test(arguments: [
        "checkouts", "checkouts/parser/.git/worktrees", "checkouts/parser/.git/modules",
        "checkouts/parser/.git/modules/Library/worktrees", "repositories", "repositories/parser-09d89c53/worktrees",
    ])
    func `a file where git keeps something for each worktree is none`(folder: String) async throws {
        self.mac.home.write("\(self.build)/\(folder)/.DS_Store", "")
        let engine = try self.mac.engine(listsKeptFolders: true)
        #expect(try await self.scan(with: engine).kept == [])
    }

    @Test
    func `it counts when it can't be told whether what git keeps is a folder`() throws {
        self.checkout.add(self.fix, branch: "fix")
        let git = "\(self.checkout.repository)/.git"
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: "\(git)/worktrees")
        #expect(!PackageClones(folder: self.build).isCheckout(git))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: "\(git)/worktrees")
    }

    /// Its permissions say it can be, as when the app has too many files open.
    @Test
    func `it counts when the submodules git keeps can't be listed`() {
        let git = "\(self.checkout.repository)/.git"
        #expect(PackageClones(folder: self.build).isCheckout(git))
        let files = FlakyFileSystem(unlisted: ["\(git)/modules"])
        #expect(!PackageClones(folder: self.build, files: files).isCheckout(git))
    }

    /// Git keeps a submodule's repository in the checkout's own, by its name.
    @Test(arguments: ["Library", "Library/modules/Vendor/HEAD/Core"], [0, 0o444])
    func `it counts after git let the submodule go, or when that can't be read`(submodule: String, mode: Int) throws {
        let packages = PackageClones(folder: self.build)
        let git = "\(self.checkout.repository)/.git"
        self.checkout.git(["--git-dir", "\(git)/modules/\(submodule)", "worktree", "add", "-q", self.fix])
        self.checkout.git(["-C", self.checkout.repository, "submodule", "--quiet", "deinit", "-f", "Library"])
        #expect(self.mac.home.exists("\(self.fix)/.git"))
        #expect(!packages.isCheckout(git))

        try FileManager.default.removeItem(atPath: "\(git)/modules/\(submodule)/worktrees")
        #expect(packages.isCheckout(git))

        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: "\(git)/modules")
        #expect(!packages.isCheckout(git))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: "\(git)/modules")
    }

    /// It leads nowhere once git packed the branch it names.
    @Test
    func `it counts when a submodule's HEAD is a link, as old versions of git made it`() throws {
        let git = "\(self.checkout.repository)/.git"
        let head = "\(git)/modules/Library/HEAD"
        self.checkout.git(["--git-dir", FileSystem.dirname(head), "worktree", "add", "-q", self.fix])
        try FileManager.default.removeItem(atPath: head)
        self.mac.home.symlink("refs/heads/packed", at: head)
        #expect(!PackageClones(folder: self.build).isCheckout(git))
    }

    @Test
    func `the clone the checkout is from counts while a worktree elsewhere has its commits`() {
        let packages = PackageClones(folder: self.build)
        #expect(packages.isClone(self.clone))

        self.checkout.git(["-C", self.clone, "worktree", "add", "-q", "-b", "fix", self.fix])
        #expect(!packages.isClone(self.clone))
    }

    /// Git keeps the worktree's commits in the checkout either way.
    @Test(arguments: ["", "\n", "\0\0"])
    func `it counts when the file that says where the worktree is says nothing`(gitdir: String) async throws {
        self.checkout.add(self.fix, branch: "fix")
        self.mac.home.write("\(self.checkout.repository)/.git/worktrees/Fix/gitdir", gitdir)

        let engine = try self.mac.engine(listsKeptFolders: true)
        #expect(try await self.scan(with: engine).kept?.map(\.repository) == [self.checkout.repository])
    }

    @Test
    func `it counts when the worktree's .git is a link into the folder`() async throws {
        self.checkout.add(self.fix, branch: "fix")
        let moved = "\(self.checkout.repository)/moved"
        try FileManager.default.moveItem(atPath: "\(self.fix)/.git", toPath: moved)
        self.mac.home.symlink(moved, at: "\(self.fix)/.git")

        let engine = try self.mac.engine(listsKeptFolders: true)
        #expect(try await self.scan(with: engine).kept?.map(\.repository) == [self.checkout.repository])
    }

    @Test
    func `a worktree behind a linked folder counts where it really is`() {
        let home = self.mac.home
        let git = "\(self.checkout.repository)/.git"
        let packages = PackageClones(folder: self.build)
        home.mkdir("\(self.build)/made")
        home.symlink("\(self.build)/made", at: home.path("Inside"))
        self.checkout.add("\(self.build)/made/fork", branch: "fork")
        home.write("\(git)/worktrees/fork/gitdir", "\(home.path("Inside/fork/.git"))\n")
        // It counts by itself, so the checkout it is from doesn't have to.
        #expect(packages.isCheckout(git))

        home.mkdir(home.path("Work"))
        home.symlink(home.path("Work"), at: "\(self.build)/work")
        self.checkout.add(home.path("Work/fix"), branch: "fix")
        home.write("\(git)/worktrees/fix/gitdir", "\(self.build)/work/fix/.git\n")
        #expect(!packages.isCheckout(git))
    }

    @Test
    func `the app cleans the folder once someone said so, and pengki keeps it`() async throws {
        self.checkout.add(self.fix, branch: "fix")
        let pengki = try self.mac.engine()
        let events = await pengki.scan().collected()
        #expect(events.result(.swiftpmBuilds)?.paths == [])
        #expect(events.warnings == ["Skipped \(self.build): it holds a git repository, checkouts/parser."])

        let app = try self.mac.engine(listsKeptFolders: true)
        let outcome = try await app.clean(self.scan(with: app), mode: .trash)
        #expect(outcome.removed.count == 1)
        #expect(outcome.warnings == [])
        #expect(!self.mac.home.exists(self.build))
    }

    @Test(arguments: ["checkouts/parser", "repositories/parser-09d89c53"])
    func `a worktree made between the scan and the clean keeps the folder`(clone: String) async throws {
        let app = try self.mac.engine(listsKeptFolders: true)
        let result = try await self.scan(with: app)
        self.checkout.git(["-C", "\(self.build)/\(clone)", "worktree", "add", "-q", "-b", "fix", self.fix])

        let outcome = await app.clean(result, mode: .delete)
        #expect(outcome.warnings == ["Skipped \(self.build): it holds a git repository, \(clone)."])
        #expect(self.mac.home.exists("\(self.build)/\(clone)"))
    }
}
