import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Scan stopwatch")
struct ScanStopwatchTests {
    private let start = ContinuousClock.now

    /// A scan's settings, listing what each flag asks for.
    private func config(extras: Bool, worktrees: Bool = false, android: Bool, agents: Bool = false) -> ScanConfig {
        var config = ScanConfig(
            home: "/Users/someone",
            projectDirectories: [],
            applicationsDirectories: [],
            includeExtras: extras,
            includeAndroid: android,
            includeWorktrees: worktrees,
        )
        config.includeAgents = agents
        return config
    }

    @Test
    func `a scan that lists nothing is timed once its items are measured`() {
        let stopwatch = ScanStopwatch(listing: self.config(extras: false, android: false), start: self.start)
        #expect(stopwatch.timing == nil)

        let timing = stopwatch.lap(.items, at: self.start + .seconds(2)).timing
        #expect(timing?.items == 2)
        #expect(timing?.total == 2)
    }

    @Test
    func `it waits for the listings the scan makes, and ends with the last of them`() {
        let measured = ScanStopwatch(
            listing: self.config(extras: true, android: true, agents: true),
            start: self.start,
        )
        .lap(.items, at: self.start + .seconds(2))
        #expect(measured.timing == nil)

        let android = measured.lap(.android, at: self.start + .seconds(5))
            .lap(.agents, at: self.start + .seconds(4))
        #expect(android.timing == nil, "the extras aren't in yet")

        let timing = android.lap(.extras, at: self.start + .milliseconds(3500)).timing
        #expect(timing?.items == 2)
        #expect(timing?.total == 5)
    }

    @Test
    func `it waits for the worktrees when the scan lists them`() {
        let listed = ScanStopwatch(
            listing: self.config(extras: true, worktrees: true, android: false),
            start: self.start,
        )
        .lap(.items, at: self.start + .seconds(2))
        .lap(.extras, at: self.start + .seconds(1))
        #expect(listed.timing == nil, "the worktrees aren't in yet")

        let timing = listed.lap(.worktrees, at: self.start + .seconds(4)).timing
        #expect(timing?.total == 4)
    }

    @Test
    func `listings in before the items wait for them`() {
        let listed = ScanStopwatch(listing: self.config(extras: true, android: false), start: self.start)
            .lap(.extras, at: self.start + .seconds(1))
        #expect(listed.timing == nil)

        let timing = listed.lap(.items, at: self.start + .seconds(3)).timing
        #expect(timing?.items == 3)
        #expect(timing?.total == 3)
    }
}
