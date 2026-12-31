import Testing
@testable import PengkiKit

/// Xcode or Simulator can open while the scan runs or the question waits, so
/// `pengki --run` looks again before it deletes.
@Suite("Xcode opened after the scan started")
struct RunningAppsAgainTests {
    private let mac = FakeMac()

    /// Runs with `app` opened after the check before the scan.
    private func run(
        _ options: CommandLineOptions,
        opening app: DeveloperApp,
        as command: CommandName = .product,
    ) async -> SessionResult {
        var tools = self.mac.tools.tools
        tools.runningApps = LaterRunningApps(app)
        let terminal = BufferTerminal(command: command, input: ["y"])
        let status = await CommandLineSession.run(
            options,
            environment: self.mac.home.environment,
            tools: tools,
            terminal: terminal,
            command: command,
        )
        return SessionResult(status: status, terminal: terminal)
    }

    @Test(arguments: [DeveloperApp.xcode, .simulator], [true, false])
    func `pengki deletes nothing, and says which to quit`(app: DeveloperApp, yes: Bool) async {
        let derivedData = self.mac.home.fill(self.mac.home.path(FakeHome.derivedData))
        let cache = self.mac.home.fill(self.mac.home.path(".npm/_cacache"))
        let run = await self.run(CommandLineOptions(run: true, yes: yes), opening: app)

        #expect(run.status == 1)
        #expect(run.standardError == "pengki: Quit \(app.rawValue) first, then run pengki --run again.\n")
        #expect(run.output.contains("Delete ") != yes, "it asked only without --yes")
        #expect(self.mac.home.isDirectory(derivedData))
        #expect(self.mac.home.isDirectory(cache))
    }

    @Test
    func `with the items Xcode uses skipped, the rest goes`() async {
        let cache = self.mac.home.fill(self.mac.home.path(".npm/_cacache"))
        let skip = "derived-data,simulators,device-installs,device-support,compile-cache,source-packages"
        let run = await self.run(CommandLineOptions(run: true, yes: true, skip: skip), opening: .xcode)

        #expect(run.status == 0)
        #expect(!self.mac.home.exists(cache))
    }

    @Test
    func `devclean looks only before the scan, as the script does`() async {
        let derivedData = self.mac.home.fill(self.mac.home.path(FakeHome.derivedData))
        let run = await self.run(CommandLineOptions(run: true, yes: true), opening: .xcode, as: .original)

        #expect(run.status == 0)
        #expect(!self.mac.home.exists(derivedData))
    }
}
