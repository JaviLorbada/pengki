import Foundation // swiftlint:disable:this unused_import - needed for chmod
import Testing
@testable import PengkiKit

@Suite("A git repository in a folder Xcode didn't make")
struct RepositoryFindingTests {
    private let mac = FakeMac()
    private var home: FakeHome {
        self.mac.home
    }

    private func find(in name: String) async throws -> RepositoryFinding {
        let folder = UnrecognizedFolder(path: self.home.path("Developer/\(name)"), isRepository: false)
        return try await self.mac.engine().check(folder).repository
    }

    @Test
    func `the folder itself, every one deeper inside, or none`() async throws {
        self.home.mkdir(self.home.path("Developer/App/.git"))
        self.home.mkdir(self.home.path("Developer/Fork/.git"))
        self.home.mkdir(self.home.path("Developer/Fork/a/vendor/.git"))
        self.home.mkdir(self.home.path("Developer/Work/client/web/.git"))
        self.home.mkdir(self.home.path("Developer/Work/client/api/.git"))
        self.home.mkdir(self.home.path("Developer/Work/client/api/sdk/.git"))
        self.home.write(self.home.path("Developer/Linked/tree/.git"), "gitdir: /elsewhere\n")
        self.home.fill(self.home.path("Developer/Notes/Old"))

        #expect(try await self.find(in: "App") == .found(itself: true, inside: []))
        #expect(try await self.find(in: "Fork") == .found(itself: true, inside: ["a/vendor"]))
        #expect(try await self.find(in: "Work")
            == .found(itself: false, inside: ["client/api", "client/api/sdk", "client/web"]))
        #expect(try await self.find(in: "Linked") == .found(itself: false, inside: ["tree"]))
        #expect(try await self.find(in: "Notes") == .notFound)
    }

    /// What git makes with `init --bare`, and keeps in a `.git`.
    private func makeBare(_ path: String) {
        self.home.write(self.home.path("\(path)/HEAD"), "ref: refs/heads/main\n")
        self.home.mkdir(self.home.path("\(path)/objects"))
        self.home.mkdir(self.home.path("\(path)/refs"))
    }

    @Test
    func `a bare one counts, and what a .git holds is only its own`() async throws {
        self.makeBare("Developer/Backup/api.git")
        #expect(try await self.find(in: "Backup") == .found(itself: false, inside: ["api.git"]))
        self.makeBare("Developer/web.git")
        #expect(try await self.find(in: "web.git") == .found(itself: true, inside: []))

        self.makeBare("Developer/App/.git")
        self.makeBare("Developer/App/.git/modules/sdk")
        self.home.write(self.home.path("Developer/App/sdk/.git"), "gitdir: ../.git/modules/sdk\n")
        #expect(try await self.find(in: "App") == .found(itself: true, inside: ["sdk"]))
        // A file called HEAD on its own says nothing.
        self.home.write(self.home.path("Developer/Notes/HEAD"), "x")
        #expect(try await self.find(in: "Notes") == .notFound)
    }

    /// Most disks ignore the case of a name, and git finds its files through
    /// them. On any other, these aren't git's.
    @Test
    func `one is found whatever the letter case of its names`() async throws {
        self.home.write(self.home.path("Developer/Linked/.GIT"), "gitdir: /elsewhere\n")
        self.home.write(self.home.path("Developer/Linked/tree/.Git"), "gitdir: /elsewhere\n")
        let ignoresCase = FileSystem.exists(self.home.path("Developer/Linked/.git"))
        #expect(try await self.find(in: "Linked")
            == (ignoresCase ? .found(itself: true, inside: ["tree"]) : .notFound))

        self.makeBare("Developer/App/.GIT")
        #expect(try await self.find(in: "App")
            == .found(itself: ignoresCase, inside: ignoresCase ? [] : [".GIT"]))

        self.home.write(self.home.path("Developer/api.git/head"), "ref: refs/heads/main\n")
        self.home.mkdir(self.home.path("Developer/api.git/objects"))
        self.home.mkdir(self.home.path("Developer/api.git/refs"))
        #expect(try await self.find(in: "api.git")
            == (ignoresCase ? .found(itself: true, inside: []) : .notFound))
    }

    /// On a case-sensitive disk `.GIT` is a folder like any other.
    @Test
    func `a bare one in a folder that git doesn't take for its own counts`() async throws {
        self.makeBare("Developer/Notes/.GIT/backup.git")
        let ignoresCase = FileSystem.exists(self.home.path("Developer/Notes/.git"))
        #expect(try await self.find(in: "Notes")
            == .found(itself: ignoresCase, inside: ignoresCase ? [] : [".GIT/backup.git"]))

        // Nor with a real `.git` next to it.
        self.home.mkdir(self.home.path("Developer/Notes/.git"))
        #expect(try await self.find(in: "Notes")
            == .found(itself: true, inside: ignoresCase ? [] : [".GIT/backup.git"]))
    }

    @Test
    func `the clones resolving packages makes don't count`() async throws {
        self.home.mkdir(self.home.path("Developer/Tool/.build/checkouts/parser/.git"))
        self.home.write(
            self.home.path("Developer/Tool/.build/checkouts/parser/Vendor/zlib/.git"),
            "gitdir: ../../.git/modules/zlib\n",
        )
        self.makeBare("Developer/Tool/.build/checkouts/parser/.git/modules/zlib")
        self.makeBare("Developer/Tool/.build/repositories/parser-09d89c53")
        #expect(try await self.find(in: "Tool") == .notFound)
    }

    /// Only a checkout and the clone it came from, named after it, are what
    /// resolving packages makes. Folders called the same may be anyone's.
    @Test
    func `someone's own ones count in folders named like the packages'`() async throws {
        self.home.mkdir(self.home.path("Developer/Notes/checkouts/client/.git"))
        self.makeBare("Developer/Notes/repositories/client.git")
        self.makeBare("Developer/Notes/repositories/client-backup")
        #expect(try await self.find(in: "Notes") == .found(
            itself: false,
            inside: ["checkouts/client", "repositories/client-backup", "repositories/client.git"],
        ))

        self.home.mkdir(self.home.path("Developer/Tool/.build/checkouts/parser/.git"))
        self.makeBare("Developer/Tool/.build/repositories/parser-09d89c53")
        self.home.mkdir(self.home.path("Developer/Tool/.build/checkouts/parser/fork/.git"))
        self.home.mkdir(self.home.path("Developer/Tool/.build/checkouts/mine/.git"))
        self.makeBare("Developer/Tool/.build/repositories/mine.git")
        #expect(try await self.find(in: "Tool") == .found(
            itself: false,
            inside: [".build/checkouts/mine", ".build/checkouts/parser/fork", ".build/repositories/mine.git"],
        ))
    }

    /// A linked worktree has a `.git` file, as a submodule does, and work of
    /// its own.
    @Test
    func `a worktree in a package's checkout counts, its submodules don't`() async throws {
        let checkouts = self.home.path("Developer/Tool/.build/checkouts")
        let modules = "\(checkouts)/parser/.git/modules"
        self.home.write("\(modules)/zlib/worktrees/mine/gitdir", "\(checkouts)/parser/mine/.git\n")
        self.home.write("\(modules)/zlib/worktrees/mine/commondir", "../..\n")
        self.home.write("\(checkouts)/parser/zlib/.git", "gitdir: ../.git/modules/zlib\n")
        self.home.write("\(checkouts)/parser/mine/.git", "gitdir: \(modules)/zlib/worktrees/mine\n")
        self.home.write("\(checkouts)/parser/.git/worktrees/fork/gitdir", "\(checkouts)/parser/fork/.git\n")
        self.home.write("\(checkouts)/parser/fork/.git", "gitdir: \(checkouts)/parser/.git/worktrees/fork\n")
        self.home.write("\(checkouts)/parser/other/.git", "gitdir: /elsewhere\n")
        self.home.write("\(checkouts)/lexer/.git", "gitdir: /elsewhere\n")
        for package in ["parser", "lexer"] {
            self.makeBare("Developer/Tool/.build/repositories/\(package)-09d89c53")
        }
        #expect(try await self.find(in: "Tool") == .found(
            itself: false,
            inside: ["lexer", "parser/fork", "parser/mine", "parser/other"].map { ".build/checkouts/\($0)" }
                + [".build/repositories/lexer-09d89c53"],
        ))
    }

    /// Names alone don't make a pair: each has to be what SwiftPM makes there.
    @Test
    func `a checkout or a clone beside something only named like its other half counts`() async throws {
        let tool = "Developer/Tool/.build"
        self.home.mkdir(self.home.path("\(tool)/checkouts/parser/.git"))
        self.home.mkdir(self.home.path("\(tool)/repositories/parser-09d89c53"))
        self.makeBare("\(tool)/repositories/lexer-09d89c53")
        self.home.mkdir(self.home.path("\(tool)/checkouts/lexer"))
        #expect(try await self.find(in: "Tool") == .found(
            itself: false,
            inside: [".build/checkouts/parser", ".build/repositories/lexer-09d89c53"],
        ))
    }

    @Test
    func `a folder it can't read, or that is gone, leaves it unknown`() async throws {
        let locked = self.home.path("Developer/Notes/locked")
        self.home.fill(locked)
        self.home.mkdir(self.home.path("Developer/Notes/client/.git"))
        unsafe chmod(locked, 0)
        defer { unsafe chmod(locked, 0o755) }
        #expect(try await self.find(in: "Notes") == .unknown)
        #expect(try await self.find(in: "Gone") == .unknown)
    }

    @Test
    func `stopping it leaves it unknown`() async throws {
        self.home.mkdir(self.home.path("Developer/App/.git"))
        let search = Task {
            while !Task.isCancelled {
                await Task.yield()
            }
            return try await self.find(in: "App")
        }
        search.cancel()
        #expect(try await search.value == .unknown)
    }

    @Test
    func `stopping it leaves it unknown, also once it has looked at everything`() async {
        let walker = HeldWalk()
        defer { walker.letGo() }
        let folder = self.home.path("Developer/App")
        self.home.mkdir(folder)
        let search = Task {
            await RepositorySearch().find(in: folder, walker: walker)
        }
        await walker.waitForEnd()
        search.cancel()
        #expect(await search.value == .unknown)
    }

    @Test
    func `stopping it doesn't wait for a read that never returns`() async {
        let folder = self.home.path("Developer/Shared")
        let walker = StuckWalk(stuck: folder)
        defer { walker.letGo() }
        let search = Task {
            await RepositorySearch().find(in: folder, walker: walker)
        }
        search.cancel()
        #expect(await search.value == .unknown)
    }
}
