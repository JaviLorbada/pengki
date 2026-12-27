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

/// The account's home is the fake one here, so the question is tried without
/// ever going near a real home.
@Suite("A development build on the account's own home")
struct ProtectedHomeCleaningTests {
    private let mac = FakeMac()
    private let note = "This is a development build, in your own home folder."

    private var protected: ProtectedHome {
        .account(self.mac.home.home)
    }

    @Test
    func `the engine says what a question adds there, and nothing in another home`() throws {
        let elsewhere = FakeHome()
        #expect(try self.mac.engine(protectedHome: self.protected).developmentNote == self.note)
        #expect(try self.mac.engine(protectedHome: .account(elsewhere.home)).developmentNote == nil)
        #expect(try self.mac.engine(protectedHome: .nowhere).developmentNote == nil)
    }

    @Test(arguments: [["--run"], ["--run", "--yes"]], [CommandName.product, .original])
    func `--run asks there, with --yes too, and deletes only on a yes`(
        arguments: [String],
        command: CommandName,
    ) async {
        let cache = self.mac.home.fill(self.mac.home.path(".npm/_cacache"))
        let no = await self.mac.run(arguments, as: command, input: ["n"], protectedHome: self.protected)
        #expect(no.status == 0)
        #expect(no.terminal.standardOutput.contains("\(self.note)\nDelete "))
        #expect(no.terminal.standardOutput.hasSuffix("Nothing deleted.\n"))
        #expect(self.mac.home.exists(cache))

        let yes = await self.mac.run(arguments, as: command, input: ["y"], protectedHome: self.protected)
        #expect(yes.status == 0)
        #expect(!self.mac.home.exists(cache))
    }

    @Test(arguments: [["--run"], ["--run", "--yes"]], [CommandName.product, .original])
    func `without a terminal to ask in, --run deletes nothing there, and doesn't offer --yes`(
        arguments: [String],
        command: CommandName,
    ) async {
        let cache = self.mac.home.fill(self.mac.home.path(".npm/_cacache"))
        let result = await self.mac.run(arguments, as: command, protectedHome: self.protected)
        #expect(result.status == 1)
        #expect(result.terminal.standardError.contains("\(command.name): \(self.note) Not deleting: "))
        #expect(!result.terminal.standardError.contains("--yes"))
        #expect(self.mac.home.exists(cache))
    }

    @Test
    func `a report asks nothing there, and --yes still answers in a fake home`() async {
        let cache = self.mac.home.fill(self.mac.home.path(".npm/_cacache"))
        let report = await self.mac.run([], as: .product, protectedHome: self.protected)
        #expect(report.status == 0)
        #expect(!report.terminal.output.contains(self.note))
        #expect(self.mac.home.exists(cache))

        let elsewhere = FakeHome()
        let clean = await self.mac.run(["--run", "--yes"], as: .product, protectedHome: .account(elsewhere.home))
        #expect(clean.status == 0)
        #expect(!clean.terminal.output.contains(self.note))
        #expect(!self.mac.home.exists(cache))
    }
}
