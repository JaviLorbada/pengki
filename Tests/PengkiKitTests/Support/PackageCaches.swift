import Foundation
@testable import PengkiKit

/// The two caches of package clones in a fake home, Xcode's builds' shared one
/// and SwiftPM's own, made with git from a package, "parser", with a submodule.
struct PackageCaches {
    /// A clone in one of the two, as git makes it.
    enum Clone: CaseIterable {
        case xcodesCheckout
        case xcodesSubmodule
        case swiftpms

        var item: Item {
            self == .swiftpms ? .swiftpmCache : .sourcePackages
        }

        /// Where its cache is, and it in its cache.
        fileprivate var paths: (cache: String, clone: String) {
            switch self {
            case .xcodesCheckout:
                ("Library/Caches/Acme/SourcePackages", "checkouts/parser")
            case .xcodesSubmodule:
                ("Library/Caches/Acme/SourcePackages", "checkouts/parser/Library")
            case .swiftpms:
                ("Library/Caches/org.swift.swiftpm", "repositories/parser-09d89c53")
            }
        }
    }

    /// The home folder, resolved, as a scan names what is in it.
    let home: String
    /// Where a worktree can be, outside the caches.
    let fix: String
    private let git: WorktreeFixture

    init(in home: FakeHome) {
        self.home = FileSystem.resolved(home.home)
        self.fix = "\(self.home)/Fix"
        self.git = WorktreeFixture(home, at: home.path("parser"))
        let library = WorktreeFixture(home, at: home.path("Library-sources"))
        self.git.git([
            "-C", self.git.repository, "-c", "protocol.file.allow=always",
            "submodule", "--quiet", "add", library.repository, "Library",
        ])
        self.git.commit(in: self.git.repository, "Add Library")
        let xcodes = self.cache(of: .xcodesCheckout)
        for cache in [xcodes, self.cache(of: .swiftpms)] {
            self.git.git(["clone", "-q", "--mirror", self.git.repository, "\(cache)/repositories/parser-09d89c53"])
        }
        home.mkdir("\(xcodes)/artifacts")
        self.git.git([
            "-c", "protocol.file.allow=always", "clone", "-q", "--recurse-submodules",
            "\(xcodes)/repositories/parser-09d89c53", "\(xcodes)/checkouts/parser",
        ])
    }

    func cache(of clone: Clone) -> String {
        "\(self.home)/\(clone.paths.cache)"
    }

    func path(of clone: Clone) -> String {
        "\(self.cache(of: clone))/\(clone.paths.clone)"
    }

    /// Where git keeps `clone`'s history, and something for each worktree.
    func gitFolder(of clone: Clone) -> String {
        switch clone {
        case .swiftpms:
            self.path(of: clone)
        case .xcodesCheckout:
            "\(self.path(of: clone))/.git"
        case .xcodesSubmodule:
            "\(self.path(of: .xcodesCheckout))/.git/modules/Library"
        }
    }

    /// Makes a worktree at `path` from `clone`, with a commit of its own.
    func addWorktree(_ path: String, to clone: Clone) {
        self.git.git(["-C", self.path(of: clone), "worktree", "add", "-q", "-b", FileSystem.basename(path), path])
        self.git.commit(in: path, "Only here")
    }

    func removeWorktree(_ path: String, of clone: Clone) {
        self.git.git(["-C", self.path(of: clone), "worktree", "remove", path])
    }
}
