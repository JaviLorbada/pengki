import Foundation
import Testing
@testable import PengkiKit

/// The caches of package clones Xcode's builds share, and SwiftPM's own. A
/// package is cloned again, but not the commits of a worktree someone made
/// from its clone: git keeps those in the clone.
@Suite("A shared package cache with a worktree's commits")
struct PackageCacheTests {
    typealias Clone = PackageCaches.Clone

    private let mac = FakeMac()
    private let caches: PackageCaches
    private let fix: String

    init() {
        self.caches = PackageCaches(in: self.mac.home)
        self.fix = self.caches.fix
    }

    @Test(arguments: Clone.allCases)
    func `pengki keeps it and names the worktree, and the app lists it as kept`(_ clone: Clone) async throws {
        let cache = self.caches.cache(of: clone)
        let pengki = try self.mac.engine(includeExtras: false)
        let before = await pengki.scan().collected()
        #expect(before.result(clone.item)?.paths == [cache])
        #expect(before.warnings == [])

        self.caches.addWorktree(self.fix, to: clone)
        let after = await pengki.scan().collected()
        #expect(after.result(clone.item)?.paths == [])
        #expect(after.result(clone.item)?.kilobytes == 0)
        #expect(after.warnings == [
            "Skipped \(cache): it has the commits of a git worktree, \(self.fix).",
        ])

        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let events = await app.scan().collected()
        let result = try #require(events.result(clone.item))
        #expect(events.warnings == [])
        #expect(result.paths == [cache])
        #expect(result.kept?.map(\.worktrees) == [[self.fix]])
        #expect(result.kept?.map(\.unread) == [nil])
        #expect(result.kept?.map(\.kilobytes) == [result.kilobytes])
        let named = clone == .swiftpms ? "repositories/parser-09d89c53" : "checkouts/parser"
        #expect(result.kept?.map(\.repositoryInside) == [named])
    }

    @Test(arguments: Clone.allCases)
    func `the app cleans it once someone said so, unless others came since the scan`(_ clone: Clone) async throws {
        let cache = self.caches.cache(of: clone)
        self.caches.addWorktree(self.fix, to: clone)
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try #require(await app.scan().collected().result(clone.item))

        let others = ["\(self.caches.home)/Again", "\(self.caches.home)/Other"]
        for other in others {
            self.caches.addWorktree(other, to: clone)
        }
        let kept = await app.clean(result, mode: .delete)
        #expect(kept.skipped == [cache])
        #expect(kept.warnings == [
            "Skipped \(cache): it has the commits of 2 git worktrees, \(others[0]) and \(others[1]).",
        ])

        for other in others {
            self.caches.removeWorktree(other, of: clone)
        }
        let cleaned = await app.clean(result, mode: .trash)
        #expect(cleaned.removed.map(\.original) == [cache])
        #expect(cleaned.warnings == [])
    }

    @Test
    func `one that can't be looked all through stays, unless someone was told`() async throws {
        self.caches.addWorktree(self.fix, to: .swiftpms)
        let cache = self.caches.cache(of: .swiftpms)
        let worktrees = "\(self.caches.path(of: .swiftpms))/worktrees"
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: worktrees)
        let warning = "Skipped \(cache): Pengki couldn't look all through it for git worktrees."
        let pengki = try await self.mac.engine(includeExtras: false).scan().collected()
        #expect(pengki.result(.swiftpmCache)?.paths == [])
        #expect(pengki.warnings.contains(warning))

        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let result = try #require(await app.scan().collected().result(.swiftpmCache))
        #expect(result.kept?.map(\.worktrees) == [[]])
        var untold = result
        untold.kept = []
        #expect(await app.clean(untold, mode: .trash).warnings == [warning])
        let trashed = try #require(await app.clean(result, mode: .trash).removed.first?.trashed)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: "\(trashed)/repositories/parser-09d89c53/worktrees",
        )
    }

    @Test
    func `one someone was told of stays if a part can't be read since, until they are told that too`() async throws {
        self.caches.addWorktree(self.fix, to: .swiftpms)
        let cache = self.caches.cache(of: .swiftpms)
        let app = try self.mac.engine(includeExtras: false, listsKeptFolders: true)
        let before = try #require(await app.scan().collected().result(.swiftpmCache))

        let closed = "repositories/kit-1a2b3c/worktrees"
        self.mac.home.mkdir("\(cache)/\(closed)")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: "\(cache)/\(closed)")
        let kept = await app.clean(before, mode: .trash)
        #expect(kept.removed.isEmpty)
        #expect(kept.warnings == ["Skipped \(cache): Pengki couldn't look all through it for git worktrees."])

        let result = try #require(await app.scan().collected().result(.swiftpmCache))
        #expect(result.kept?.map(\.worktrees) == [[self.fix]])
        #expect(result.kept?.map(\.unread) == [["\(cache)/\(closed)"]])
        let trashed = try #require(await app.clean(result, mode: .trash).removed.first?.trashed)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: "\(trashed)/\(closed)")
    }

    @Test(arguments: Clone.allCases)
    func `one whose worktrees can't be listed stays, in the scan and in the clean`(_ clone: Clone) async throws {
        self.caches.addWorktree(self.fix, to: clone)
        let cache = self.caches.cache(of: clone)
        let git = self.caches.gitFolder(of: clone)
        let files = FlakyFileSystem(unlisted: ["\(git)/worktrees"])
        let warning = "Skipped \(cache): Pengki couldn't look all through it for git worktrees."
        let engine = { listsKeptFolders in
            try self.mac.engine(includeExtras: false, listsKeptFolders: listsKeptFolders, files: files)
        }
        let pengki = try await engine(false).scan().collected()
        #expect(pengki.result(clone.item)?.paths == [])
        #expect(pengki.warnings == [warning])

        let app = try engine(true)
        var result = try #require(await app.scan().collected().result(clone.item))
        #expect(result.kept?.map(\.unread) == [["\(git)/worktrees"]])
        result.kept = []
        #expect(await app.clean(result, mode: .delete).warnings == [warning])
        #expect(self.mac.home.exists("\(git)/worktrees/Fix"))
    }

    @Test
    func `devclean takes it as the script does`() async {
        self.caches.addWorktree(self.fix, to: .swiftpms)
        let session = await self.mac.devclean("--run", "--yes")
        #expect(session.status == 0)
        #expect(!self.mac.home.exists(self.caches.cache(of: .swiftpms)))
    }
}
