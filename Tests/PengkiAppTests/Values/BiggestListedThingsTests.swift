import Foundation
import Testing
@testable import PengkiApp
@testable import PengkiKit

@Suite("The biggest things beside the Overview's")
struct BiggestListedThingsTests {
    /// The sample data's today.
    private let now = Date(timeIntervalSince1970: 1_792_000_000)

    private func daysAgo(_ days: Double) -> Date {
        self.now.addingTimeInterval(-days * 24 * 3600)
    }

    private func list(
        _ filter: ThingsFilter = .everything,
        rows: [ScanRow] = [],
        extras: Extras? = nil,
        android: AndroidReport? = nil,
        agents: [AgentTool]? = nil,
    ) -> [BigThing] {
        BiggestThings(
            rows: rows,
            extras: extras,
            android: android,
            agents: agents,
            running: [],
            now: self.now,
            staleDays: 30,
        ).list(filter)
    }

    private func xcode(_ version: String, kilobytes: Int64, opened: Double?, selected: Bool = false) -> InstalledXcode {
        InstalledXcode(
            path: "/Applications/Xcode-\(version).app",
            version: version,
            build: "1",
            kilobytes: kilobytes,
            lastOpened: opened.map(self.daysAgo),
            isSelected: selected,
        )
    }

    @Test
    func `every screen's things come in one list, each on its own screen`() {
        let things = self.list(
            rows: [
                ScanRow(.npmCache, .measured, kilobytes: 9_000_000),
                ScanRow(.simulators, .measured, kilobytes: 8192),
            ],
            extras: Extras(
                xcodes: [self.xcode("27.0", kilobytes: 9_500_000, opened: 3)],
                runtimes: Array(sampleExtras.runtimes.prefix(1)),
                worktrees: Array(sampleWorktrees.suffix(3).prefix(1)),
                simulators: Array(sampleSimulators.suffix(1)),
            ),
            android: AndroidReport(
                studios: sampleAndroid.studios,
                emulators: sampleAndroid.emulators,
                gradleCaches: sampleAndroid.gradleCaches,
            ),
            agents: [AgentTool(name: "Atlas", parts: [AgentPart(kind: .history, paths: [], kilobytes: 8_000_000)])],
        )
        #expect(things.map(\.name) == [
            "Xcode 27.0 (1)", "npm cache", "History", "iOS 27.1 (24A94401)", "Pixel 10 Pro With A Long Name",
            "Dependency and build caches", "Android Studio Preview With A Long Name 2025.3",
            "marble-game-exploration-2c9287", "iPhone 17",
        ])
        #expect(things.map(\.place.screen) == [
            .xcodeVersions, .overview, .agentTool("Atlas"), .simulatorRuntimes, .androidSDK, .gradleCaches,
            .androidStudios, .worktrees, .simulators,
        ])
    }

    @Test
    func `gathering dust has only what its own screen would flag, in its words`() {
        let things = self.list(
            .gatheringDust,
            extras: Extras(
                xcodes: [
                    self.xcode("26.4", kilobytes: 11_000_000, opened: 156),
                    self.xcode("27.0", kilobytes: 12_000_000, opened: 3),
                ],
                runtimes: sampleExtras.runtimes,
                simulators: sampleSimulators,
            ),
            android: sampleAndroid,
        )
        #expect(things.allSatisfy { $0.recency == .unused })
        #expect(things.map(\.lastUse) == [
            "156 days unused", "601 days unused", "235 days unused, no simulators", "54 days unused",
            "98 days unused", "601 days unused", "30 days unused", "runtime gone",
        ])
    }

    @Test
    func `the selected Xcode and a booted simulator come last, however big or long unused`() {
        let things = self.list(extras: Extras(
            xcodes: [self.xcode("27.2", kilobytes: 90, opened: 400, selected: true)],
            simulators: [
                Simulator(named: "Booted", state: "Booted", kilobytes: 80, daysAgo: 60),
                Simulator(named: "Idle", kilobytes: 1, daysAgo: 2),
            ],
        ))
        #expect(things.map(\.name) == ["Idle", "Xcode 27.2 (1)", "Booted"])
        #expect(things.map(\.lastUse).suffix(2) == ["selected", "booted"])
        #expect(things.map(\.recency) == [.recent, .inUse, .inUse])
    }

    @Test
    func `a worktree Pengki keeps frees nothing, comes last, and says why`() throws {
        let things = self.list(extras: Extras(worktrees: [
            GitWorktree(named: "kept", ignoredFiles: [".env"]),
            GitWorktree(named: "removable"),
        ]))
        #expect(things.map(\.name) == ["removable", "kept"])
        #expect(things.map(\.freedKilobytes) == [623_000, 0])
        let kept = try #require(things.last)
        #expect(kept.kilobytes == 623_000)
        #expect(kept.detail == "Holds .env, which git ignores")
    }

    @Test
    func `without a date nothing is claimed, and it gathers no dust`() {
        let agents = [AgentTool(name: "Atlas", parts: [AgentPart(kind: .sandboxImages, paths: [], kilobytes: 5)])]
        let extras = Extras(xcodes: [self.xcode("26.0", kilobytes: 9, opened: nil)])
        let things = self.list(extras: extras, agents: agents)
        #expect(things.map(\.lastUse) == ["last opened unknown", nil])
        #expect(things.allSatisfy { $0.recency == nil })
        #expect(self.list(.gatheringDust, extras: extras, agents: agents).isEmpty)
    }
}
