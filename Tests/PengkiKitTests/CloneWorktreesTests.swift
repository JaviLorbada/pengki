import Foundation
import Testing
@testable import PengkiKit

/// Git keeps something in a clone for each worktree made from it, with where
/// that one is.
@Suite("The worktrees made from a package cache's clones")
struct CloneWorktreesTests {
    private let mac = FakeMac()
    private let caches: PackageCaches

    init() {
        self.caches = PackageCaches(in: self.mac.home)
    }

    /// Where git keeps the checkout's submodules.
    private var modules: String {
        "\(self.caches.path(of: .xcodesCheckout))/.git/modules"
    }

    @Test(arguments: PackageCaches.Clone.allCases)
    func `finds where each is, once and in order`(_ clone: PackageCaches.Clone) {
        #expect(CloneWorktrees(in: self.caches.cache(of: clone)).paths == [])

        let again = "\(self.caches.home)/Again"
        for path in [self.caches.fix, again] {
            self.caches.addWorktree(path, to: clone)
        }
        let found = CloneWorktrees(in: self.caches.cache(of: clone))
        #expect(found.paths == [again, self.caches.fix])
        #expect(found.unread == [])
    }

    @Test(arguments: [false, true])
    func `one of a submodule counts when HEAD is a link, or in the submodule's name`(isLink: Bool) throws {
        self.caches.addWorktree(self.caches.fix, to: .xcodesSubmodule)
        if isLink {
            try FileManager.default.removeItem(atPath: "\(self.modules)/Library/HEAD")
            self.mac.home.symlink("refs/heads/packed", at: "\(self.modules)/Library/HEAD")
        } else {
            self.mac.home.mkdir("\(self.modules)/Vendor/HEAD")
            try FileManager.default.moveItem(
                atPath: "\(self.modules)/Library",
                toPath: "\(self.modules)/Vendor/HEAD/Library",
            )
        }
        #expect(CloneWorktrees(in: self.caches.cache(of: .xcodesSubmodule)).paths == [self.caches.fix])
    }

    @Test(arguments: [
        "repositories",
        "repositories/parser-09d89c53/worktrees",
        "checkouts",
        "checkouts/parser/.git/worktrees",
        "checkouts/parser/.git/modules",
        "checkouts/parser/.git/modules/Library/worktrees",
    ])
    func `the file Finder leaves in a folder someone opened is none, nor a part that can't be read`(folder: String) {
        let cache = self.caches.cache(of: .xcodesCheckout)
        self.mac.home.write("\(cache)/\(folder)/.DS_Store", "")
        let found = CloneWorktrees(in: cache)
        #expect(found.paths == [])
        #expect(found.unread == [])
    }

    @Test
    func `one counts when it can't be told whether it is a folder`() throws {
        self.caches.addWorktree(self.caches.fix, to: .swiftpms)
        let worktrees = "\(self.caches.path(of: .swiftpms))/worktrees"
        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: worktrees)
        #expect(CloneWorktrees(in: self.caches.cache(of: .swiftpms)).paths == ["\(worktrees)/Fix"])
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: worktrees)
    }

    /// Its permissions say it can be, as when the app has too many files open.
    @Test(arguments: [
        "repositories",
        "repositories/parser-09d89c53/worktrees",
        "checkouts",
        "checkouts/parser/.git/worktrees",
        "checkouts/parser/.git/modules",
        "checkouts/parser/.git/modules/Library/worktrees",
    ])
    func `a folder that couldn't be listed may have some, not none`(folder: String) {
        let cache = self.caches.cache(of: .xcodesCheckout)
        let files = FlakyFileSystem(unlisted: ["\(cache)/\(folder)"])
        #expect(CloneWorktrees(in: cache, files: files).unread == ["\(cache)/\(folder)"])
    }

    @Test
    func `submodules that can't be looked at, only listed, may have some too`() throws {
        self.caches.addWorktree(self.caches.fix, to: .xcodesSubmodule)
        let cache = self.caches.cache(of: .xcodesSubmodule)
        #expect(CloneWorktrees(in: cache).unread == [])

        try FileManager.default.setAttributes([.posixPermissions: 0o444], ofItemAtPath: self.modules)
        #expect(CloneWorktrees(in: cache).unread == [self.modules])
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: self.modules)
    }
}
