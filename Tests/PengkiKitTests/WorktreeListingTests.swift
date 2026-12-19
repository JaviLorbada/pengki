import Testing
@testable import PengkiKit

@Suite("Listing worktrees")
struct WorktreeListingTests {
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
}
