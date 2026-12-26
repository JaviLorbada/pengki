import Foundation
import Testing
@testable import PengkiKit

@Suite("The home a development build protects")
struct ProtectedHomeTests {
    @Test
    func `the account's own home is covered however it is written, and a fake one isn't`() throws {
        let home = FakeHome()
        let other = FakeHome()
        let protected = ProtectedHome(inDevelopment: true, accountHome: home.home)
        home.symlink(home.home, at: home.outside("link"))
        home.mkdir(home.path("Library"))
        let spellings = ["\(home.home)/", home.path("Library/.."), home.home.uppercased(), home.outside("link")]
        for path in [home.home] + spellings {
            #expect(protected.covers(path), "\(path)")
        }
        let resolved = try #require(FileSystem.physicalDirectory(home.home))
        #expect(protected.covers(resolved))

        home.mkdir(home.outside("home2"))
        #expect(!protected.covers(home.outside("home2")))
        withExtendedLifetime(other) {
            #expect(!protected.covers(other.home))
        }
    }

    @Test
    func `a folder that holds the account's home, or is inside it, is covered too`() {
        let home = FakeHome()
        let protected = ProtectedHome(inDevelopment: true, accountHome: home.home)
        #expect(protected.covers(home.root))
        #expect(protected.covers("/"))
        #expect(protected.covers(home.projects))
    }

    @Test
    func `what can't be told apart is covered, and a released build covers nothing`() {
        let home = FakeHome()
        #expect(ProtectedHome(inDevelopment: true, accountHome: nil).covers(home.home))
        #expect(ProtectedHome(inDevelopment: true, accountHome: home.path("gone")).covers(home.home))
        #expect(ProtectedHome(inDevelopment: true, accountHome: home.home).covers(home.path("gone")))
        #expect(!ProtectedHome(inDevelopment: false, accountHome: home.home).covers(home.home))
    }

    @Test
    func `the account's home comes from the user database, whatever HOME says`() throws {
        let account = try #require(ProtectedHome.accountHome())
        #expect(account == FileManager.default.homeDirectory(forUser: NSUserName())?.path)
        #if DEBUG
        #expect(ProtectedHome.current == .account(account))
        #expect(ProtectedHome.currentForApp == .account(account))
        #expect(Dependencies(tools: .unavailable).protectedHome == .account(account))
        #endif
    }
}

/// The account's home is the fake one here, so the guard is tried without
/// ever going near a real home.
@Suite("A development build on the account's own home")
struct ProtectedHomeCleaningTests {
    private let mac = FakeMac()

    private func engine() throws -> Engine {
        try self.mac.engine(includeSimulators: true, protectedHome: .account(self.mac.home.home))
    }

    private func result(_ item: Item, paths: [String] = []) -> ItemResult {
        ItemResult(item: item, paths: paths, kilobytes: 4, location: "")
    }

    @Test(arguments: [["--run"], ["--run", "--yes"], ["--run", "--yes", "--skip", "homebrew"]])
    func `--run stops before anything is asked, scanned or touched, and says why`(arguments: [String]) async {
        let cache = self.mac.home.fill(self.mac.home.path(".npm/_cacache"))
        for command in [CommandName.product, .original] {
            let result = await self.mac.run(
                arguments,
                as: command,
                input: ["y"],
                protectedHome: .account(self.mac.home.home),
            )
            #expect(result.status == 1)
            #expect(result.terminal.standardOutput.isEmpty)
            #expect(result.terminal.standardError.hasPrefix("\(command.name): This is a development build"))
        }
        #expect(self.mac.home.exists(cache))
        #expect(self.mac.tools.log.calls.isEmpty)
    }

    @Test
    func `a report still runs there, and --run still deletes in a fake home`() async {
        let cache = self.mac.home.fill(self.mac.home.path(".npm/_cacache"))
        let report = await self.mac.run([], as: .product, protectedHome: .account(self.mac.home.home))
        #expect(report.status == 0)
        #expect(self.mac.home.exists(cache))

        let elsewhere = FakeHome()
        let clean = await self.mac.run(["--run", "--yes"], as: .product, protectedHome: .account(elsewhere.home))
        #expect(clean.status == 0)
        #expect(!self.mac.home.exists(cache))
    }

    @Test
    func `a clean asked to delete moves to the Trash, whole items and parts alike`() async throws {
        let engine = try self.engine()
        let folders = try ["one", "two"].map {
            try #require(FileSystem.physicalDirectory(self.mac.home.fill(self.mac.home.path("Library/Caches/\($0)"))))
        }
        let whole = await engine.clean(self.result(.npmCache, paths: [folders[0]]), mode: .delete)
        #expect(whole.mode == .trash)
        #expect(whole.canPutBack)

        var item = self.result(.npmCache, paths: [folders[1]])
        item.folderKilobytes = [folders[1]: 4]
        let parts = await engine.clean([.folder(folders[1])], of: item, mode: .delete)
        #expect(parts.outcome.canPutBack)

        _ = await engine.putBack(whole)
        _ = await engine.putBack(parts.outcome)
        for folder in folders {
            #expect(self.mac.home.exists(folder))
        }
    }

    @Test(arguments: [Item.simulators, .homebrew], [CleanMode.trash, .delete])
    func `simctl and brew delete nothing, and the clean says so`(item: Item, mode: CleanMode) async throws {
        let outcome = try await self.engine().clean(self.result(item), mode: mode)
        #expect(outcome.toolSucceeded == false)
        #expect(outcome.warnings == [ProtectedHome.skipped(item)])
        #expect(self.mac.tools.log.calls.isEmpty)
    }

    @Test
    func `runtimes, simulators and worktrees stay`() async throws {
        self.mac.tools.stubRuntimes()
        self.mac.tools.stubDeviceSets()
        let fixture = WorktreeFixture(self.mac.home)
        let clean = fixture.add(self.mac.home.path(".tool/worktrees/clean"), branch: "clean")
        let engine = try self.engine()
        let extras = await engine.extras()
        let hasShutdown = extras.simulators.contains(where: \.isShutdown)
        #expect(hasShutdown)
        let worktree = try #require(extras.worktrees.first)
        let runtime = try #require(extras.runtimes.first)
        #expect(await !engine.removeWorktree(worktree))
        #expect(await !engine.removeRuntime(runtime))
        for action in [Simulator.Action.delete, .erase] {
            let done = await engine.perform(action, on: extras.simulators)
            #expect(done == 0)
        }
        #expect(self.mac.home.exists(clean))
        #expect(!self.mac.tools.log.calls.contains {
            $0.contains(" delete ") || $0.contains(" erase ") || $0.contains("worktree remove")
        })
    }
}
