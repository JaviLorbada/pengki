import Foundation
import Testing
@testable import PengkiKit

@Suite("Listing worktrees")
struct WorktreeListingTests {
    /// Git before 2.36, whose `worktree list` doesn't know `-z`.
    private struct OldGit: ProcessRunning {
        let git: LiveProcessRunner

        func locate(_ name: String) -> String? {
            self.git.locate(name)
        }

        func run(
            _ name: String,
            _ arguments: [String],
            input: Data?,
            passthrough: Bool,
            stopsWhenCancelled: Bool,
        ) async -> ProcessOutput? {
            guard !arguments.contains("worktree") || !arguments.contains("-z") else {
                return ProcessOutput(status: 129)
            }

            return await self.git.run(
                name, arguments, input: input, passthrough: passthrough, stopsWhenCancelled: stopsWhenCancelled,
            )
        }
    }

    @Test
    func `a scan sends the worktrees on their own, after the extras`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")

        let events = try await mac.engine().scan().collected()

        let extras = try #require(events.firstIndex {
            if case let .extras(extras) = $0 {
                extras.worktrees.isEmpty
            } else {
                false
            }
        })
        let worktrees = try #require(events.firstIndex {
            if case let .worktrees(worktrees) = $0 {
                worktrees.map(\.name) == ["clean"]
            } else {
                false
            }
        })
        #expect(extras < worktrees)
    }

    @Test
    func `pengki's report lists the worktrees after the runtimes`() async {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")
        guard case let .options(options) = CommandLineOptions.check([], command: .product) else {
            Issue.record("a report takes no arguments")
            return
        }

        let terminal = BufferTerminal(input: nil)
        _ = await CommandLineSession.run(
            options,
            environment: home.environment,
            dependencies: Dependencies(tools: mac.tools.tools),
            terminal: terminal,
            command: .product,
        )

        #expect(terminal.output.containsInOrder("Simulator runtimes\n", "Git worktrees\n  clean"))
    }

    @Test
    func `worktrees listed on their own replace the extras' worktrees and nothing else`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let fixture = WorktreeFixture(home)
        fixture.add(home.path(".tool/worktrees/clean"), branch: "clean")
        home.makeXcode(home.path("Applications/Xcode.app"), version: "27.0", build: "27A266a")
        let listed = try await mac.engine().extras()
        let withoutWorktrees = Extras(xcodes: listed.xcodes, runtimes: listed.runtimes, simulators: listed.simulators)

        #expect(!listed.xcodes.isEmpty && !listed.worktrees.isEmpty)
        #expect(listed.replacing(worktrees: []) == withoutWorktrees)
        #expect(withoutWorktrees.replacing(worktrees: listed.worktrees) == listed)
    }

    @Test
    func `a worktree with a line break in its path is listed and removed, and its build folders count`() async throws {
        let builds = WorktreeBuilds()
        let busy = builds.fixture.add("\(builds.home)/.agent/worktrees/busy\nlines", branch: "busy")
        let clean = builds.fixture.add("\(builds.home)/.agent/worktrees/clean\nlines", branch: "clean")
        let folder = builds.build(in: busy)
        let engine = try builds.mac.engine(clock: builds.later)

        #expect(try await builds.scan(with: engine).result.paths == [folder])
        let worktrees = await engine.extras().worktrees
        #expect(Set(worktrees.map(\.name)) == ["feature", "busy\nlines", "clean\nlines"])
        let removed = try #require(worktrees.first { $0.branch == "clean" })
        #expect(await engine.removeWorktree(removed) == .removed)
        #expect(!builds.mac.home.exists(clean))
    }

    @Test
    func `a git that doesn't know -z still lists the worktrees`() async throws {
        let builds = WorktreeBuilds()
        let old = LiveGitClient(runner: OldGit(git: LiveProcessRunner(environment: builds.mac.home.environment)))

        let listing = try #require(await old.worktreeList(in: builds.fixture.repository))
        #expect(GitWorktreeList(listing).linkedWorktrees == [.init(path: builds.worktree, branch: "feature")])
        #expect(await old.worktreeList(in: builds.home) == nil)
    }

    @Test
    func `a line break in a path or in why one is locked ends nothing`() {
        let listing = [
            "worktree /r/App", "HEAD 1111", "branch refs/heads/main", "",
            "worktree /r/two\nlines", "HEAD 2222", "detached", "locked until\nprunable", "", "",
        ].joined(separator: "\0")

        #expect(GitWorktreeList(listing).linkedWorktrees == [.init(path: "/r/two\nlines", isLocked: true)])
    }
}
